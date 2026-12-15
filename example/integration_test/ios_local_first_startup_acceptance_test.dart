import 'dart:io';

import 'package:app/data/services/portable_master_key.dart';
import 'package:app/features/profiles/profile_models.dart';
import 'package:app/features/sessions/session_controller.dart';
import 'package:app/features/shell/shell_screen.dart';
import 'package:app/features/terminal/terminal.dart';
import 'package:app/startup/app_startup_host.dart';
import 'package:app/startup/app_startup_models.dart';
import 'package:app/startup/production_app_startup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'iOS starts locally without an API and persists encrypted SSH profiles',
    (tester) async {
      expect(Platform.isIOS, isTrue);

      final support = Directory.systemTemp.createTempSync(
        'ianvs-ios-local-first-support-',
      );
      final documents = Directory.systemTemp.createTempSync(
        'ianvs-ios-local-first-documents-',
      );
      final coordinator = createProductionAppStartupCoordinator(
        platform: TargetPlatform.iOS,
        masterKeyRepository: PortableMasterKeyRepository(
          storage: _FixedPortableMasterKeyStorage(
            PortableMasterKey.fromSecret(
              'ios-local-first-acceptance-key-material',
            ).portableValue,
          ),
          allowCreation: false,
          allowLegacyMigration: false,
        ),
        appSupportDirectoryResolver: () async => support,
        appDocumentsDirectoryResolver: () async => documents,
        secureRecovery: (_) async => null,
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await coordinator.close();
        for (final directory in <Directory>[support, documents]) {
          if (directory.existsSync()) {
            directory.deleteSync(recursive: true);
          }
        }
      });

      await tester.pumpWidget(
        AppStartupHost(
          coordinator: coordinator,
          disposeCoordinator: false,
          enableShellAnimations: false,
        ),
      );
      final launch = Stopwatch()..start();
      while (coordinator.state is AppStartupLoading &&
          launch.elapsed < const Duration(seconds: 30)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();

      expect(coordinator.state, isA<AppStartupDataSetupRequired>());
      expect(
        (coordinator.state as AppStartupDataSetupRequired).canSkip,
        isTrue,
      );
      expect(
        find.byKey(const Key('app-startup-mobile-welcome')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('app-startup-use-local-api')), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(const Key('app-startup-configure-llm')), findsNothing);
      await binding.takeScreenshot('first-launch-sign-in');
      debugPrint('CAPTURE_SIM_WELCOME');
      await tester.pump(const Duration(seconds: 4));

      final local = find.byKey(const Key('app-startup-skip-data-api'));
      expect(local.hitTestable(), findsOneWidget);
      await tester.tap(local);
      final startup = Stopwatch()..start();
      while (coordinator.state is! AppStartupReady &&
          startup.elapsed < const Duration(seconds: 30)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();

      expect(coordinator.state, isA<AppStartupReady>());
      expect(find.byKey(const Key('app-startup-mobile-welcome')), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('ios-ssh-profile-empty-state')),
        findsOneWidget,
      );
      await binding.takeScreenshot('first-launch-local-home');
      final graph = (coordinator.state as AppStartupReady).graph;
      expect(graph.dataApiRuntime, isNull);
      expect(graph.persistenceRepositories.usesDataApi, isFalse);

      const port = int.fromEnvironment('FIXTURE_PORT');
      const password = String.fromEnvironment('FIXTURE_PASSWORD');
      expect(port, greaterThan(0));
      expect(password, isNotEmpty);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
        listen: false,
      );
      final sessions = container.read(sessionControllerProvider.notifier);
      Future<void> until(bool Function() ready, String label) async {
        final elapsed = Stopwatch()..start();
        while (!ready()) {
          if (elapsed.elapsed > const Duration(seconds: 40)) {
            final state = container.read(sessionControllerProvider);
            fail(
              'Timed out at $label, session=${state.activeSessionId}, error=${state.lastError}',
            );
          }
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tap(String key) async {
        final target = find.byKey(Key(key));
        await until(() => target.evaluate().isNotEmpty, key);
        await tester.pumpAndSettle();
        if (target.hitTestable().evaluate().isEmpty) {
          await Scrollable.ensureVisible(
            tester.element(target),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
        }
        debugPrint('Tap $key at ${tester.getRect(target)}');
        expect(target.hitTestable(), findsOneWidget, reason: key);
        await tester.tap(target);
        await tester.pump(const Duration(milliseconds: 500));
      }

      await tap('ios-ssh-create-profile');
      for (final entry in {
        'ssh-host': '127.0.0.1',
        'ssh-user': 'trail-fixture',
        'ssh-port': '$port',
        'ssh-password': password,
      }.entries) {
        await tap(entry.key);
        final editor = tester.state<EditableTextState>(
          find.descendant(
            of: find.byKey(Key(entry.key)),
            matching: find.byType(EditableText),
          ),
        );
        expect(editor.widget.focusNode.hasFocus, isTrue, reason: entry.key);
        editor.updateEditingValue(
          TextEditingValue(
            text: entry.value,
            selection: TextSelection.collapsed(offset: entry.value.length),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          editor.widget.controller.text == entry.value,
          isTrue,
          reason: entry.key,
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
      }
      await tap('ssh-connect');
      final accept = find.byKey(const Key('ssh-host-key-accept'));
      String screen() {
        final id = container.read(sessionControllerProvider).activeSessionId;
        if (id == null) return '';
        return sessions
            .viewportFor(id)
            .frame
            .rows
            .map((line) => line.text)
            .join('\n');
      }

      await until(
        () => accept.evaluate().isNotEmpty || screen().contains('TRAIL_READY'),
        'SSH handshake',
      );
      if (accept.evaluate().isNotEmpty) {
        await tap('ssh-host-key-accept');
      }
      await until(() => screen().contains('TRAIL_READY'), 'SSH prompt');
      final saved = await graph.persistenceRepositories.profiles.load();
      final connection = saved.profiles
          .singleWhere((p) => p.connection.port == port)
          .connection;
      expect(connection.host, '127.0.0.1');
      expect(connection.user, 'trail-fixture');
      expect(
        await File('${support.path}/ianvs_profiles.json').readAsString(),
        isNot(contains(password)),
      );
      final viewport = find.byType(TerminalViewport);
      await until(() => viewport.evaluate().isNotEmpty, 'terminal view');
      expect(tester.getSize(viewport).height, greaterThan(0));
      final terminal = tester.widget<TerminalViewport>(viewport);
      expect(terminal.readOnly, isFalse);
      terminal.inputController.sendText("printf 'TRAIL_%s' PONG\r");
      await until(
        () => screen().contains('TRAIL_PONG'),
        'response in terminal',
      );
      expect(tester.takeException(), isNull);
      debugPrint(
        'Verified fresh local entry, saved SSH connection and interactive TRAIL_PONG in native viewport',
      );
      debugPrint('CAPTURE_SIM_TERMINAL');
      await tester.pump(const Duration(seconds: 4));
      await sessions.closeSession(
        container.read(sessionControllerProvider).activeSessionId!,
      );
      await tester.pump(const Duration(milliseconds: 500));

      final profile = defaultTerminalProfile().copyWith(
        id: 'local-first-acceptance',
        name: 'Local SSH acceptance',
        connection: const TerminalConnectionConfig.ssh(
          host: 'offline.example.test',
          user: 'acceptance-user',
          password: 'local-first-ssh-secret',
        ),
      );
      await graph.persistenceRepositories.profiles.save(
        TerminalProfilesDocument(profiles: [profile]),
      );
      final reloaded = await graph.persistenceRepositories.profiles.load();
      expect(reloaded.profiles.single.id, profile.id);
      expect(
        reloaded.profiles.single.connection.password,
        'local-first-ssh-secret',
      );
      final persisted = await File(
        '${support.path}/ianvs_profiles.json',
      ).readAsString();
      expect(persisted, isNot(contains('local-first-ssh-secret')));
    },
  );
}

final class _FixedPortableMasterKeyStorage implements PortableMasterKeyStorage {
  const _FixedPortableMasterKeyStorage(this.value);

  final String value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String portableValue) {
    throw StateError('The acceptance test master key is read-only.');
  }
}
