import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../helpers/dart_library_graph.dart';

void main() {
  group(DartLibraryGraphScanner, () {
    late Directory fixtureDirectory;

    setUp(() {
      fixtureDirectory = Directory.systemTemp.createTempSync(
        'shell_architecture_test.',
      );
    });

    tearDown(() {
      if (fixtureDirectory.existsSync()) {
        fixtureDirectory.deleteSync(recursive: true);
      }
    });

    test('counts a part after it is migrated to a real import', () {
      _writeFixture(
        fixtureDirectory,
        'shell_screen.dart',
        "part 'shell_screen_feature.dart';\n",
      );
      _writeFixture(
        fixtureDirectory,
        'shell_screen_feature.dart',
        "part of 'shell_screen.dart';\nfinal value = 1;\n",
      );

      final partGraph = _fixtureScanner(fixtureDirectory).scan();
      expect(partGraph.files, hasLength(2));

      _writeFixture(
        fixtureDirectory,
        'shell_screen.dart',
        "import 'shell_screen_feature.dart';\n",
      );
      _writeFixture(
        fixtureDirectory,
        'shell_screen_feature.dart',
        'final value = 1;\n',
      );

      final libraryGraph = _fixtureScanner(fixtureDirectory).scan();
      expect(libraryGraph.files, hasLength(2));
      expect(
        libraryGraph.files,
        contains(
          File(
            '${fixtureDirectory.path}/shell_screen_feature.dart',
          ).resolveSymbolicLinksSync(),
        ),
      );
    });

    test('rejects an unregistered owned real library as an orphan', () {
      _writeFixture(fixtureDirectory, 'shell_screen.dart', 'void root() {}\n');
      _writeFixture(
        fixtureDirectory,
        'shell_screen_orphan.dart',
        'void orphan() {}\n',
      );

      expect(
        _fixtureScanner(fixtureDirectory).scan,
        throwsA(
          isA<DartLibraryGraphException>().having(
            (error) => error.message,
            'message',
            contains('orphaned'),
          ),
        ),
      );
    });

    test(
      'counts multiline conditional imports and recursive export chains',
      () {
        _writeFixture(fixtureDirectory, 'shell_screen.dart', """
import
  'shell_screen_default.dart'
  if (dart.library.io)
    'shell_screen_io.dart';
export
  'package:fixture/shell_screen_exports.dart';
""");
        _writeFixture(
          fixtureDirectory,
          'shell_screen_default.dart',
          'final target = "default";\n',
        );
        _writeFixture(
          fixtureDirectory,
          'shell_screen_io.dart',
          "export 'shell_screen_nested.dart';\n",
        );
        _writeFixture(
          fixtureDirectory,
          'shell_screen_exports.dart',
          'final exported = true;\n',
        );
        _writeFixture(
          fixtureDirectory,
          'shell_screen_nested.dart',
          'final nested = true;\n',
        );

        final graph = _fixtureScanner(fixtureDirectory).scan();

        expect(graph.files, hasLength(5));
      },
    );

    test('counts non-prefixed relative package and conditional libraries', () {
      _writeFixture(fixtureDirectory, 'shell_screen.dart', """
import 'relative_feature.dart';
export 'package:fixture/package_feature.dart';
import 'conditional_default.dart'
  if (dart.library.io) 'conditional_io.dart';
""");
      _writeFixture(
        fixtureDirectory,
        'relative_feature.dart',
        'final value = 1;\n',
      );
      _writeFixture(
        fixtureDirectory,
        'package_feature.dart',
        'final packageValue = true;\n',
      );
      _writeFixture(
        fixtureDirectory,
        'conditional_default.dart',
        'final conditionalValue = false;\n',
      );
      _writeFixture(
        fixtureDirectory,
        'conditional_io.dart',
        'final conditionalValue = true;\n',
      );

      final graph = _fixtureScanner(fixtureDirectory).scan();
      final relativeFilePath = File(
        '${fixtureDirectory.path}/relative_feature.dart',
      ).resolveSymbolicLinksSync();

      expect(graph.files, hasLength(5));
      expect(graph.files, contains(relativeFilePath));
    });

    test('ignores metadata strings and finds the following directives', () {
      _writeFixture(fixtureDirectory, 'shell_screen.dart', """
@DirectiveMetadata(
  label: 'import not_a_directive.dart',
  values: <String>['export neither_is_this.dart', 'part nor_this.dart'],
)
import 'metadata_target.dart';
""");
      _writeFixture(
        fixtureDirectory,
        'metadata_target.dart',
        'final reached = true;\n',
      );

      final graph = _fixtureScanner(fixtureDirectory).scan();

      expect(graph.files, hasLength(2));
    });

    test('follows imports after generic named metadata designations', () {
      _writeFixture(fixtureDirectory, 'shell_screen.dart', '''
@DirectiveMetadata<String>.named(
  nested: <Object>[
    "import 'not_a_directive.dart';",
    <String, Object>{
      'part': r"part 'also_not_a_directive.dart';",
      'export': <String>["export 'still_not_a_directive.dart';"],
    },
  ],
)
@annotations.shell.Metadata<int>.named
import 'named_metadata_target.dart';
''');
      _writeFixture(
        fixtureDirectory,
        'named_metadata_target.dart',
        'final value = 1;\n',
      );

      final graph = _fixtureScanner(fixtureDirectory).scan();
      final targetPath = File(
        '${fixtureDirectory.path}/named_metadata_target.dart',
      ).resolveSymbolicLinksSync();

      expect(graph.files, hasLength(2));
      expect(graph.files, contains(targetPath));
    });

    test('rejects a cross-directory dependency without an allowlist entry', () {
      final externalDirectory = Directory('${fixtureDirectory.path}_external')
        ..createSync();
      addTearDown(() {
        if (externalDirectory.existsSync()) {
          externalDirectory.deleteSync(recursive: true);
        }
      });
      _writeFixture(
        fixtureDirectory,
        'shell_screen.dart',
        "import '../${externalDirectory.path.split(Platform.pathSeparator).last}/shared.dart';\n",
      );
      _writeFixture(externalDirectory, 'shared.dart', 'final shared = true;\n');

      expect(
        _fixtureScanner(fixtureDirectory).scan,
        throwsA(
          isA<DartLibraryGraphException>().having(
            (error) => error.message,
            'message',
            contains('without an explicit allowlist entry'),
          ),
        ),
      );
    });

    test('rejects a missing local directive target', () {
      _writeFixture(
        fixtureDirectory,
        'shell_screen.dart',
        "import 'shell_screen_missing.dart';\n",
      );

      expect(
        _fixtureScanner(fixtureDirectory).scan,
        throwsA(
          isA<DartLibraryGraphException>().having(
            (error) => error.message,
            'message',
            contains('missing local file'),
          ),
        ),
      );
    });

    test('rejects duplicate local directive targets', () {
      _writeFixture(fixtureDirectory, 'shell_screen.dart', """
import 'shell_screen_feature.dart';
export 'shell_screen_feature.dart';
""");
      _writeFixture(
        fixtureDirectory,
        'shell_screen_feature.dart',
        'final feature = true;\n',
      );

      expect(
        _fixtureScanner(fixtureDirectory).scan,
        throwsA(
          isA<DartLibraryGraphException>().having(
            (error) => error.message,
            'message',
            contains('Duplicate local directive target'),
          ),
        ),
      );
    });

    test('counts each library once when import and export cycles exist', () {
      _writeFixture(
        fixtureDirectory,
        'shell_screen.dart',
        "import 'shell_screen_feature.dart';\n",
      );
      _writeFixture(
        fixtureDirectory,
        'shell_screen_feature.dart',
        "export 'shell_screen.dart';\n",
      );

      final graph = _fixtureScanner(fixtureDirectory).scan();

      expect(graph.files, hasLength(2));
      expect(graph.cycles, hasLength(1));
    });

    test('rejects a part-of directive naming a different owner', () {
      _writeFixture(
        fixtureDirectory,
        'shell_screen.dart',
        "part 'shell_screen_feature.dart';\n",
      );
      _writeFixture(
        fixtureDirectory,
        'shell_screen_feature.dart',
        "part of 'different_owner.dart';\n",
      );

      expect(
        _fixtureScanner(fixtureDirectory).scan,
        throwsA(
          isA<DartLibraryGraphException>().having(
            (error) => error.message,
            'message',
            contains('does not name its declaring library'),
          ),
        ),
      );
    });
  });

  group('shell screen dependencies', () {
    test(
      'resolves owned libraries without orphaned parts or forbidden imports',
      () {
        final shellScreen = _shellScreenFile();
        final scanner = DartLibraryGraphScanner(
          entrypoint: shellScreen,
          packageName: 'app',
          packageLibDirectory: shellScreen.parent.parent.parent,
          ownedDirectory: shellScreen.parent,
          orphanProtectedFiles: _orphanProtectedShellScreenFiles(
            shellScreen.parent,
          ),
          allowedExternalFiles: _allowedShellExternalDependencies(
            shellScreen.parent.parent.parent,
          ),
        );

        final graph = scanner.scan();
        expect(graph.files, contains(shellScreen.resolveSymbolicLinksSync()));

        final shellSource = shellScreen.readAsStringSync();
        for (final migratedPart in const <String>[
          'shell_screen_recording_library.dart',
          'shell_screen_command_menu.dart',
          'shell_screen_chrome_empty_states.dart',
          'shell_screen_shared_buttons.dart',
          'shell_screen_window_title_bar.dart',
          'shell_screen_sidebar.dart',
          'shell_screen_search.dart',
          'shell_screen_replay_timeline.dart',
          'shell_screen_sheets.dart',
          'shell_screen_ssh_empty_state.dart',
          'shell_screen_mobile_navigation.dart',
          'shell_screen_chrome_approval.dart',
        ]) {
          expect(shellSource, isNot(contains("part '$migratedPart';")));
        }

        final shellDir = shellScreen.parent;
        final shellPath = shellScreen.resolveSymbolicLinksSync();
        for (final relativePath in const <String>[
          'terminal_search_scope.dart',
          'mobile_shell_menu_actions.dart',
          'instant_replay_driver.dart',
          'widgets/pane_divider_handle.dart',
          'widgets/shell_command_menu.dart',
          'widgets/shell_action_buttons.dart',
          'widgets/shell_empty_states.dart',
          'widgets/shell_approval.dart',
          'widgets/shell_window_title_bar.dart',
          'widgets/session_sidebar.dart',
          'widgets/terminal_search_bar.dart',
          'widgets/replay_timeline.dart',
          'widgets/terminal_overlay_indicators.dart',
          'widgets/ssh_shell_empty_state.dart',
          'widgets/mobile_shell_navigation.dart',
          'widgets/shell_status_banners.dart',
          'widgets/instant_replay_controls.dart',
        ]) {
          final file = File('${shellDir.path}/$relativePath');
          expect(file.existsSync(), isTrue, reason: 'Missing $relativePath');
          final resolved = file.resolveSymbolicLinksSync();
          expect(graph.files, contains(resolved));
          final source = file.readAsStringSync();
          expect(source, isNot(contains('part of ')));
          expect(source, isNot(contains("import 'shell_screen.dart';")));
          expect(source, isNot(contains("import '../shell_screen.dart';")));
          expect(
            source,
            isNot(contains('package:app/features/shell/shell_screen.dart')),
          );
          expect(resolved, isNot(equals(shellPath)));
        }
      },
    );
  });
}

File _shellScreenFile() {
  const rootPath = 'example/lib/features/shell/shell_screen.dart';
  const packagePath = 'lib/features/shell/shell_screen.dart';
  return File(File(rootPath).existsSync() ? rootPath : packagePath);
}

Iterable<File> _orphanProtectedShellScreenFiles(
  Directory shellDirectory,
) sync* {
  for (final entity in shellDirectory.listSync(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    final basename = entity.uri.pathSegments.last;
    if (basename == 'shell_screen.dart' ||
        (basename.startsWith('shell_screen_') && basename.endsWith('.dart'))) {
      yield entity;
    }
  }
}

DartLibraryGraphScanner _fixtureScanner(Directory fixtureDirectory) {
  return DartLibraryGraphScanner(
    entrypoint: File('${fixtureDirectory.path}/shell_screen.dart'),
    packageName: 'fixture',
    packageLibDirectory: fixtureDirectory,
    ownedDirectory: fixtureDirectory,
    orphanProtectedFiles: fixtureDirectory
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart')),
  );
}

void _writeFixture(Directory root, String relativePath, String source) {
  final file = File('${root.path}/$relativePath');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(source);
}

Iterable<File> _allowedShellExternalDependencies(Directory libDirectory) {
  const paths = <String>[
    'data/configuration/oauth_sign_in_panel.dart',
    'data/configuration/data_api_configuration.dart',
    'data/configuration/data_api_configuration_providers.dart',
    'data/configuration/data_api_configuration_repository.dart',
    'data/repositories/data_api_repository_helpers.dart',
    'data/services/data_api_auth_contract.dart',
    'data/services/data_api_client.dart',
    'data/services/data_api_migration_service.dart',
    'data/services/data_api_remote_fallback.dart',
    'data/services/data_api_runtime.dart',
    'data/sync/api_sync_panel.dart',
    'data/sync/local_first_sync.dart',
    'data/services/portable_master_key.dart',
    'l10n/l10n.dart',
    // Shell registers history capture before application teardown.
    'platform/app_shutdown_coordinator.dart',
    'platform/clipboard_bridge.dart',
    'platform/corrupt_file_quarantine.dart',
    'platform/local_json_file.dart',
    'platform/terminal_graphic_image_actions.dart',
    'ui/app_ui.dart',
    'ui/foundation/app_theme_tokens.dart',
    // Shell consumes action identity and the unified timeline model; AI keeps
    // execution, approval and provider state behind its controller boundary.
    'features/ai/ai_models.dart',
    'features/ai/ai_model_catalog.dart',
    'features/ai/terminal_ai_journal.dart',
    'features/ai/unified_terminal_timeline.dart',
    'features/ai/ai_settings.dart',
    'features/ai/ai_settings_dialog.dart',
    'features/ai/terminal_ai_controller.dart',
    // The AI feature owns serialization; Shell only binds session lifetimes.
    'features/ai/terminal_ai_history_binding.dart',
    'features/ai/terminal_ai_history_repository.dart',
    // Shell reuses the code preview for explicit paste confirmation.
    'features/ai/terminal_ai_message.dart',
    // AI owns connection/receipt routing and native evidence presentation;
    // Shell only creates sessions and assembles these feature boundaries.
    'features/ai/terminal_ai_connections.dart',
    // The dedicated observer projects terminal state without a PTY write sink.
    'features/ai/terminal_ai_observer.dart',
    'features/ai/terminal_ai_retained_timeline.dart',
    'features/ai/terminal_ai_runtime.dart',
    'features/ai/terminal_ai_workspace.dart',
    'features/config/local_terminal_config_bootstrap.dart',
    'features/config/local_terminal_config_models.dart',
    'features/config/local_terminal_key_event_resolver.dart',
    'features/config/local_terminal_keybinding_resolver.dart',
    'features/config/shortcut_editor.dart',
    'features/layout/local_terminal_layout_models.dart',
    'features/layout/terminal_layout_action_reducer.dart',
    'features/layout/terminal_layout_production_callbacks.dart',
    'features/persistence/versioned_document.dart',
    'features/policies/local_terminal_notification_dispatcher.dart',
    'features/policies/local_terminal_paste_decision.dart',
    'features/policies/local_terminal_policy_action_reducer.dart',
    'features/policies/local_terminal_policy_models.dart',
    'features/policies/local_terminal_policy_production_callbacks.dart',
    'features/preferences/app_preferences_models.dart',
    'features/productivity/shell_productivity_action_reducer.dart',
    'features/productivity/shell_productivity_models.dart',
    'features/productivity/shell_productivity_production_callbacks.dart',
    'features/profiles/profile_editor.dart',
    'features/profiles/profile_models.dart',
    'features/profiles/profiles_sheet.dart',
    'features/recording/recording_duration_formatter.dart',
    'features/recording/recording_library_controller.dart',
    'features/recording/recording_library_view.dart',
    'features/recording/sampled_recording_library.dart',
    'features/recording/sampled_recording_player.dart',
    'features/recording/sampled_recording_search_dialog.dart',
    'features/recording/recording_retention_dialog.dart',
    'features/recording/mobile_replay_player.dart',
    // Shell consumes frame navigation; recording owns the event selection rule.
    'features/recording/recording_replay_navigation.dart',
    'features/recording/recording_replay_search_index.dart',
    'features/recording/replay_viewport_layout.dart',
    'features/security/master_key_management.dart',
    'features/sessions/session_controller.dart',
    'features/sessions/session_ports.dart',
    'features/sessions/session_state.dart',
    'features/sessions/shell_capabilities_dialog.dart',
    'features/sessions/terminal_event_coordinator.dart',
    'features/sessions/terminal_session_launch_policy.dart',
    'features/sftp/sftp_side_panel.dart',
    'features/ssh/new_session_launcher.dart',
    'features/ssh/ssh_auth_prompt.dart',
    'features/ssh/ssh_feature_access.dart',
    'features/ssh/ssh_profile_import_service.dart',
    'features/terminal/selection_controller.dart',
    'features/terminal/selection_resize_guard.dart',
    'features/terminal/terminal.dart',
    'features/terminal/terminal_input_controller.dart',
    'features/terminal/terminal_painter_models.dart',
    'features/terminal/terminal_viewport.dart',
    'features/terminal/terminal_viewport_colors.dart',
    'features/terminal_composer/command_blocks_pane.dart',
    'features/terminal_composer/composer_pane.dart',
    'features/terminal_composer/terminal_mode.dart',
    'features/terminal_composer/terminal_mode_indicator.dart',
    'features/visual/local_terminal_diagnostics_exporter.dart',
    'features/visual/local_terminal_layout_template_applier.dart',
    'features/visual/local_terminal_scrollback_exporter.dart',
    'features/visual/local_terminal_visual_action_reducer.dart',
    'features/visual/local_terminal_visual_models.dart',
    'features/visual/local_terminal_visual_production_callbacks.dart',
  ];
  return paths.map((path) => File.fromUri(libDirectory.uri.resolve(path)));
}
