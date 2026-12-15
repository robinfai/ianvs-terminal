import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../platform/corrupt_file_quarantine.dart';
import '../../platform/local_file_collision.dart';
import '../../platform/local_json_file.dart';
import 'local_terminal_visual_models.dart';

const int maxLocalTerminalThemePresets = 100;
const int localTerminalThemeLibraryCurrentSchemaVersion = 1;
const int _maxPersistedThemePresetEntriesToScan =
    maxLocalTerminalThemePresets * 4;

typedef LocalTerminalThemeDirectoryResolver = Future<Directory> Function();

final class UnsupportedLocalTerminalThemeLibrarySchemaVersion
    implements Exception {
  const UnsupportedLocalTerminalThemeLibrarySchemaVersion(this.version);

  final Object? version;

  @override
  String toString() =>
      'Unsupported terminal theme library schema version: $version; expected '
      '$localTerminalThemeLibraryCurrentSchemaVersion.';
}

class LocalTerminalThemeRepository {
  LocalTerminalThemeRepository({
    LocalTerminalThemeDirectoryResolver? directoryResolver,
  }) : _directoryResolver = directoryResolver ?? getApplicationSupportDirectory;

  final LocalTerminalThemeDirectoryResolver _directoryResolver;

  Future<List<LocalTerminalThemePreset>> load() async {
    final file = await _themesFile();
    if (!await file.exists()) {
      return const <LocalTerminalThemePreset>[];
    }

    try {
      final raw = await file.readAsString();
      final decodedDocument = jsonDecode(raw);
      if (decodedDocument is! Map<String, Object?>) {
        throw const UnsupportedLocalTerminalThemeLibrarySchemaVersion(null);
      }
      final document = decodedDocument;
      final version = document['schema_version'];
      if (version != localTerminalThemeLibraryCurrentSchemaVersion) {
        throw UnsupportedLocalTerminalThemeLibrarySchemaVersion(version);
      }
      final decoded = document['presets'];
      if (decoded is! List<Object?>) {
        throw const FormatException(
          'Theme preset library must contain a presets list.',
        );
      }
      return _uniqueUsablePresets(
        decoded
            .take(_maxPersistedThemePresetEntriesToScan)
            .map(_objectMap)
            .whereType<Map<Object?, Object?>>()
            .map(LocalTerminalThemePreset.fromJson),
      );
    } on FormatException {
      await quarantineCorruptFile(file);
      await save(const <LocalTerminalThemePreset>[]);
      return const <LocalTerminalThemePreset>[];
    }
  }

  Future<void> save(List<LocalTerminalThemePreset> presets) async {
    final file = await _themesFile();
    await writeStringAtomically(
      file,
      jsonEncode(<String, Object?>{
        'schema_version': localTerminalThemeLibraryCurrentSchemaVersion,
        'presets': _uniqueUsablePresets(
          presets,
        ).map((preset) => preset.toJson()).toList(growable: false),
      }),
    );
  }

  Future<File> exportPreset(LocalTerminalThemePreset preset) async {
    final directory = await _directoryResolver();
    await directory.create(recursive: true);
    final safePresetId = safeExportBasename(preset.id, LocalExportKind.theme);
    final file = await nextAvailableFile(
      File('${directory.path}/$safePresetId.ianvs-terminal-theme.json'),
    );
    await writeStringAtomically(file, preset.encode());
    return file;
  }

  Future<File> _themesFile() async {
    final directory = await _directoryResolver();
    return File('${directory.path}/ianvs_themes.json');
  }

  List<LocalTerminalThemePreset> _uniqueUsablePresets(
    Iterable<LocalTerminalThemePreset> presets,
  ) {
    final seenIds = <String>{};
    final unique = <LocalTerminalThemePreset>[];
    for (final preset in presets) {
      final id = preset.id.trim();
      if (id.isEmpty || preset.name.trim().isEmpty || !seenIds.add(id)) {
        continue;
      }
      unique.add(preset);
      if (unique.length >= maxLocalTerminalThemePresets) {
        break;
      }
    }
    return unique;
  }
}

Map<Object?, Object?>? _objectMap(Object? value) {
  if (value is Map<Object?, Object?>) {
    return value;
  }
  if (value is Map) {
    return value.cast<Object?, Object?>();
  }
  return null;
}
