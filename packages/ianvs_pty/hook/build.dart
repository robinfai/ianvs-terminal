import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

import 'native_dependencies.dart';

const _assetName = 'libianvs_core.dylib';
const _cargoBuildJobs = '2';

/// Repository-relative location of an optional, CI-produced prebuilt library.
/// Dart build hooks run with a sanitized environment, so the hand-off is a
/// file with a strict manifest rather than process environment variables.
const _prebuiltDirectory = 'build/ci/prebuilt-core/';
const _prebuiltFingerprintPaths = <String>[
  'native/',
  'packages/ianvs_pty/hook/',
  'tools/build_core.sh',
];

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) {
      return;
    }
    final code = input.config.code;
    if (code.targetOS != OS.macOS) {
      return;
    }
    if (code.linkModePreference == LinkModePreference.static) {
      throw UnsupportedError('ianvs_pty requires dynamic linking on macOS.');
    }

    final target = switch (code.targetArchitecture) {
      Architecture.arm64 => 'aarch64-apple-darwin',
      Architecture.x64 => 'x86_64-apple-darwin',
      final architecture => throw UnsupportedError(
        'Unsupported ianvs_pty macOS architecture: $architecture',
      ),
    };
    final repositoryRoot = input.packageRoot.resolve('../../');
    final nativeRoot = input.packageRoot.resolve('../../native/');
    final coreRoot = nativeRoot.resolve('core/');
    final manifest = coreRoot.resolve('Cargo.toml');
    if (!File.fromUri(manifest).existsSync()) {
      throw StateError(
        'ianvs_pty native sources are missing. Depend on the complete '
        'ianvs-terminal repository, not a copied package directory.',
      );
    }

    final asset = input.outputDirectory.resolve(_assetName);
    final reused = await _useVerifiedPrebuiltLibrary(
      repositoryRoot: repositoryRoot,
      architecture: code.targetArchitecture,
      destination: asset,
    );
    if (!reused) {
      await _buildWithCargo(
        outputDirectory: input.outputDirectory,
        code: code,
        target: target,
        coreRoot: coreRoot,
        manifest: manifest,
        asset: asset,
      );
    }

    for (final dependency in nativeBuildDependencies(nativeRoot)) {
      output.dependencies.add(dependency.uri);
    }
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: _assetName,
        file: asset,
        linkMode: DynamicLoadingBundled(),
      ),
    );
  });
}

Future<void> _buildWithCargo({
  required Uri outputDirectory,
  required CodeConfig code,
  required String target,
  required Uri coreRoot,
  required Uri manifest,
  required Uri asset,
}) async {
  final cargoTargetDirectory = outputDirectory.resolve('cargo-target/');
  final macOSSDKRoot = await _macOSSDKRoot();
  final environment = <String, String>{
    ..._rustToolchainEnvironment(Platform.environment),
    // A cold native build links several host build scripts before compiling
    // the target library. Letting Cargo use every logical CPU can make ld
    // fail under memory pressure, while Flutter reports only the final cc
    // exit code. Keep the hook deterministic and bounded.
    'CARGO_BUILD_JOBS': _cargoBuildJobs,
    'CARGO_TARGET_DIR': cargoTargetDirectory.toFilePath(),
    'MACOSX_DEPLOYMENT_TARGET': '${code.macOS.targetVersion}.0',
    // Flutter provides clang/ld/ar as absolute Xcode paths. Unlike
    // /usr/bin/cc, that clang does not discover the active macOS SDK on its
    // own, so Rust host build scripts otherwise fail to link libSystem.
    'SDKROOT': macOSSDKRoot,
  };
  final cCompiler = code.cCompiler;
  if (cCompiler != null) {
    final cargoTarget = target.toUpperCase().replaceAll('-', '_');
    final ccTarget = target.replaceAll('-', '_');
    final compiler = cCompiler.compiler.toFilePath();
    final archiver = cCompiler.archiver.toFilePath();
    environment
      ..['CARGO_TARGET_${cargoTarget}_LINKER'] = compiler
      ..['CC_$ccTarget'] = compiler
      ..['AR_$ccTarget'] = archiver
      ..['HOST_CC'] = compiler
      ..['HOST_AR'] = archiver;
  }
  final cargoArguments = <String>[
    'build',
    '--locked',
    '--release',
    '--manifest-path',
    manifest.toFilePath(),
    '--target',
    target,
  ];
  final startedAt = DateTime.now().toUtc();
  final cargoTimer = Stopwatch()..start();
  final result = await Process.run(
    'cargo',
    cargoArguments,
    workingDirectory: coreRoot.toFilePath(),
    environment: environment,
  );
  cargoTimer.stop();
  // Hook stdout is normally captured by Flutter. Persist an explicit metric
  // so CI can distinguish native compilation from test startup/execution.
  // Record only build configuration, never the entire process environment.
  final cargoTargetKey = target.toUpperCase().replaceAll('-', '_');
  final ccTargetKey = target.replaceAll('-', '_');
  final metric = <String, Object?>{
    'schema_version': 1,
    'started_at': startedAt.toIso8601String(),
    'elapsed_ms': cargoTimer.elapsedMilliseconds,
    'exit_code': result.exitCode,
    'profile': 'release',
    'target': target,
    'manifest_path': manifest.toFilePath(),
    'working_directory': coreRoot.toFilePath(),
    'target_directory': cargoTargetDirectory.toFilePath(),
    'arguments': cargoArguments,
    'build_environment': <String, String>{
      for (final key in <String>[
        'CARGO_BUILD_JOBS',
        'CARGO_TARGET_DIR',
        'CARGO_HOME',
        'RUSTUP_HOME',
        'MACOSX_DEPLOYMENT_TARGET',
        'SDKROOT',
        'CARGO_TARGET_${cargoTargetKey}_LINKER',
        'CC_$ccTargetKey',
        'AR_$ccTargetKey',
        'HOST_CC',
        'HOST_AR',
      ])
        if (environment.containsKey(key)) key: environment[key]!,
    },
  };
  await File.fromUri(
    outputDirectory.resolve('ianvs-cargo-build.json'),
  ).writeAsString('${jsonEncode(metric)}\n');
  stdout.writeln(
    'Native Cargo build: ${cargoTimer.elapsedMilliseconds} ms; '
    'target=$target; profile=release; exit=${result.exitCode}; '
    'directory=${cargoTargetDirectory.toFilePath()}',
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      'cargo',
      cargoArguments,
      '${result.stdout}\n${result.stderr}',
      result.exitCode,
    );
  }

  final builtLibrary = cargoTargetDirectory.resolve(
    '$target/release/$_assetName',
  );
  await _installBundledLibrary(builtLibrary: builtLibrary, asset: asset);
}

/// Reuses a CI-produced library only when its manifest proves it belongs to
/// this exact source tree, architecture and content. Absence of the manifest
/// means a normal Cargo build; an invalid manifest fails closed.
Future<bool> _useVerifiedPrebuiltLibrary({
  required Uri repositoryRoot,
  required Architecture architecture,
  required Uri destination,
}) async {
  final directory = repositoryRoot.resolve(_prebuiltDirectory);
  final manifestFile = File.fromUri(directory.resolve('manifest.json'));
  if (!manifestFile.existsSync()) {
    return false;
  }
  final architectureName = switch (architecture) {
    Architecture.arm64 => 'arm64',
    Architecture.x64 => 'x86_64',
    final other => throw UnsupportedError(
      'Unsupported prebuilt macOS architecture: $other',
    ),
  };
  Never reject(String reason) => throw StateError(
    'Invalid prebuilt native library manifest '
    '(${manifestFile.path}): $reason. Delete $_prebuiltDirectory to rebuild.',
  );

  final Object? decoded;
  try {
    decoded = jsonDecode(await manifestFile.readAsString());
  } on FormatException catch (error) {
    reject(error.message);
  }
  if (decoded is! Map<String, Object?>) {
    reject('expected a JSON object');
  }
  final expectedSha = '${decoded['sha256']}'.toLowerCase();
  final expectedFingerprint = '${decoded['fingerprint']}'.toLowerCase();
  final sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
  if (decoded['schema_version'] != 1 ||
      decoded['architecture'] != architectureName ||
      !sha256Pattern.hasMatch(expectedSha) ||
      !sha256Pattern.hasMatch(expectedFingerprint)) {
    reject('unsupported schema, architecture or digest');
  }

  final listing = await Process.run('git', <String>[
    '-C',
    repositoryRoot.toFilePath(),
    'ls-files',
    '-s',
    '--',
    ..._prebuiltFingerprintPaths,
  ]);
  if (listing.exitCode != 0) {
    reject('cannot fingerprint the native sources with git');
  }
  final actualFingerprint = await _sha256OfText('${listing.stdout}');
  if (actualFingerprint != expectedFingerprint) {
    reject(
      'source fingerprint mismatch (expected $expectedFingerprint, '
      'got $actualFingerprint)',
    );
  }

  final source = File.fromUri(directory.resolve(_assetName));
  if (!source.existsSync()) {
    reject('$_assetName is missing');
  }
  final shaResult = await Process.run('shasum', <String>[
    '-a',
    '256',
    source.path,
  ]);
  if (shaResult.exitCode != 0) {
    reject('cannot hash $_assetName');
  }
  final actualSha = '${shaResult.stdout}'
      .trim()
      .split(RegExp(r'\s+'))
      .first
      .toLowerCase();
  if (actualSha != expectedSha) {
    reject('library SHA-256 mismatch (expected $expectedSha, got $actualSha)');
  }
  final lipoResult = await Process.run('lipo', <String>[
    source.path,
    '-verify_arch',
    architectureName,
  ]);
  if (lipoResult.exitCode != 0) {
    reject('$_assetName does not contain architecture $architectureName');
  }
  await _installBundledLibrary(builtLibrary: source.uri, asset: destination);
  stdout.writeln(
    'Reused verified prebuilt native library: ${source.path} '
    '($architectureName)',
  );
  return true;
}

Future<String> _sha256OfText(String text) async {
  final process = await Process.start('shasum', const <String>['-a', '256']);
  process.stdin.write(text);
  await process.stdin.close();
  final output = await process.stdout.transform(utf8.decoder).join();
  await process.stderr.drain<void>();
  if (await process.exitCode != 0) {
    throw StateError('shasum failed while fingerprinting native sources.');
  }
  return output.trim().split(RegExp(r'\s+')).first.toLowerCase();
}

Future<void> _installBundledLibrary({
  required Uri builtLibrary,
  required Uri asset,
}) async {
  await File.fromUri(builtLibrary).copy(asset.toFilePath());
  final installName = await Process.run('install_name_tool', <String>[
    '-id',
    '@rpath/$_assetName',
    asset.toFilePath(),
  ]);
  if (installName.exitCode != 0) {
    throw ProcessException(
      'install_name_tool',
      <String>['-id', '@rpath/$_assetName', asset.toFilePath()],
      '${installName.stdout}\n${installName.stderr}',
      installName.exitCode,
    );
  }
}

Future<String> _macOSSDKRoot() async {
  final result = await Process.run('xcrun', const <String>[
    '--sdk',
    'macosx',
    '--show-sdk-path',
  ]);
  final sdkRoot = '${result.stdout}'.trim();
  if (result.exitCode != 0 ||
      sdkRoot.isEmpty ||
      !Directory(sdkRoot).existsSync()) {
    throw ProcessException(
      'xcrun',
      const <String>['--sdk', 'macosx', '--show-sdk-path'],
      '${result.stdout}\n${result.stderr}',
      result.exitCode,
    );
  }
  return sdkRoot;
}

Map<String, String> _rustToolchainEnvironment(Map<String, String> environment) {
  final resolved = <String, String>{...environment};
  if (resolved['CARGO_HOME']?.isNotEmpty == true &&
      resolved['RUSTUP_HOME']?.isNotEmpty == true) {
    return resolved;
  }

  for (final entry in (resolved['PATH'] ?? '').split(':')) {
    if (!entry.endsWith('/.cargo/bin')) {
      continue;
    }
    final cargoHome = Directory(entry).parent;
    final rustupHome = Directory('${cargoHome.parent.path}/.rustup');
    if (!cargoHome.existsSync() || !rustupHome.existsSync()) {
      continue;
    }
    resolved.putIfAbsent('CARGO_HOME', () => cargoHome.path);
    resolved.putIfAbsent('RUSTUP_HOME', () => rustupHome.path);
    break;
  }
  return resolved;
}
