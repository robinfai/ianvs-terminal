import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';

/// Baseline for direct `ImportDirective` references (including conditional
/// imports) to `package:ianvs_terminal/` and `package:ianvs_pty/` across
/// `example/lib/`.
///
/// Scope note: Phase 1 locks direct `import` directives only; `export`
/// directives are intentionally excluded from this baseline.
///
/// These sets must only shrink as callers migrate behind the app facades
/// (`features/terminal/terminal.dart` and `features/pty/pty.dart`). Adding a
/// new direct importer fails the test; removing one without updating the set
/// also fails so stale exemptions cannot be silently reused later.
const Set<String> _ianvsTerminalDirectImportBaseline = <String>{
  'features/ai/ai_models.dart',
  'features/ai/terminal_ai_connections.dart',
  'features/ai/terminal_ai_controller.dart',
  'features/ai/terminal_ai_history_binding.dart',
  'features/ai/terminal_ai_journal.dart',
  'features/ai/terminal_ai_observer.dart',
  'features/ai/terminal_ai_retained_timeline.dart',
  'features/ai/terminal_ai_runtime.dart',
  'features/ai/terminal_ai_workspace.dart',
  'features/ai/unified_terminal_timeline.dart',
  'features/pty/ios_sandbox_shell_backend.dart',
  'features/recording/local_session_recording_repository.dart',
  'features/recording/recording_replay_navigation.dart',
  'features/recording/recording_replay_search_index.dart',
  'features/recording/sampled_recording_library.dart',
  'features/recording/sampled_recording_player.dart',
  'features/recording/sampled_recording_search_controller.dart',
  'features/recording/sampled_replay_controller.dart',
  'features/sessions/terminal_event_coordinator.dart',
  'features/shell/widgets/desktop_session_status.dart',
  'features/terminal/selection_resize_guard.dart',
  'features/terminal/terminal_input_controller.dart',
  'features/terminal/terminal_viewport.dart',
  'features/terminal_composer/command_blocks_pane.dart',
  'features/terminal_composer/composer_pane.dart',
  'platform/clipboard_bridge.dart',
  'platform/terminal_graphic_image_actions.dart',
  'ui/foundation/app_theme.dart',
  'ui/previews/ai_observation_preview.dart',
  'ui/previews/command_blocks_preview.dart',
  'ui/previews/composer_preview.dart',
  'ui/previews/composer_preview_data.dart',
  'ui/previews/desktop_component_states_preview.dart',
  'ui/previews/desktop_evidence_preview.dart',
  'ui/previews/mobile_prd_component_previews.dart',
  'ui/previews/terminal_ai_workspace_preview.dart',
};

const Set<String> _ianvsPtyDirectImportBaseline = <String>{
  'features/pty/ios_sandbox_shell_backend.dart',
  'features/pty/pty.dart',
  'features/shell/shell_screen.dart',
  'features/ssh/ssh_profile_import_service.dart',
  'startup/app_startup_coordinator.dart',
  'startup/app_startup_models.dart',
};

void main() {
  test('direct package:ianvs_terminal imports match frozen baseline', () {
    final actual = _collectDirectImporters('package:ianvs_terminal/');
    _expectExactBaseline(
      packagePrefix: 'package:ianvs_terminal/',
      actual: actual,
      baseline: _ianvsTerminalDirectImportBaseline,
    );
  });

  test('direct package:ianvs_pty imports match frozen baseline', () {
    final actual = _collectDirectImporters('package:ianvs_pty/');
    _expectExactBaseline(
      packagePrefix: 'package:ianvs_pty/',
      actual: actual,
      baseline: _ianvsPtyDirectImportBaseline,
    );
  });
}

void _expectExactBaseline({
  required String packagePrefix,
  required Set<String> actual,
  required Set<String> baseline,
}) {
  final added = (actual.difference(baseline)).toList()..sort();
  final removed = (baseline.difference(actual)).toList()..sort();
  expect(
    added,
    isEmpty,
    reason:
        'New direct imports of $packagePrefix were added outside the frozen '
        'baseline:\n${added.join('\n')}',
  );
  expect(
    removed,
    isEmpty,
    reason:
        'Remove stale baseline entries for $packagePrefix so exemptions '
        'cannot silently reappear:\n${removed.join('\n')}',
  );
}

Set<String> _collectDirectImporters(String packagePrefix) {
  final libDir = _exampleLibDirectory();
  final libPrefix = '${libDir.path}${Platform.pathSeparator}';
  final importers = <String>{};

  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) {
      continue;
    }
    final result = parseFile(
      path: entity.path,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );
    if (result.errors.isNotEmpty) {
      fail('Parse error in ${entity.path}: ${result.errors.first}');
    }
    var matches = false;
    for (final directive
        in result.unit.directives.whereType<ImportDirective>()) {
      final primaryUri = directive.uri.stringValue;
      if (primaryUri != null && primaryUri.startsWith(packagePrefix)) {
        matches = true;
        break;
      }
      for (final configuration in directive.configurations) {
        final conditionalUri = configuration.uri.stringValue;
        if (conditionalUri != null &&
            conditionalUri.startsWith(packagePrefix)) {
          matches = true;
          break;
        }
      }
      if (matches) break;
    }
    if (matches) {
      final relative = entity.path
          .substring(libPrefix.length)
          .replaceAll(Platform.pathSeparator, '/');
      importers.add(relative);
    }
  }
  return importers;
}

Directory _exampleLibDirectory() {
  const fromRoot = 'example/lib';
  const fromExample = 'lib';
  return Directory(
    Directory(fromRoot).existsSync() ? fromRoot : fromExample,
  ).absolute;
}
