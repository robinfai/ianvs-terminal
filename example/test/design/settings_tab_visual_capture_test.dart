import 'dart:io';

import 'package:app/data/configuration/data_api_configuration.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'configuration_capture_binding.dart';
import 'settings_capture.dart';
import 'visual_capture_fonts.dart';

void main() {
  ConfigurationCaptureBinding();
  if (!Platform.isMacOS) {
    test(
      'settings tab visual captures require macOS rendering',
      () {},
      skip: true,
    );
    return;
  }

  setUpAll(() => loadVisualCaptureFonts(productionIcons: true));

  const reviewPath =
      'goldens/configuration-forms-20260909/interaction-review/after';
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('captures compact desktop shortcut menu ${brightness.name}', (
      tester,
    ) async {
      await pumpSettingsForCapture(
        tester,
        surfaceSize: const Size(800, 600),
        brightness: brightness,
      );
      await tester.tap(find.byKey(const Key('defaults-section-shortcuts')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('$reviewPath/shortcuts-${brightness.name}.png'),
      );
      await tester.tap(find.byKey(const Key('shortcut-editor-category')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('$reviewPath/category-menu-${brightness.name}.png'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('captures profile menu with descriptive rows', (tester) async {
    await pumpSettingsForCapture(tester, surfaceSize: const Size(800, 600));
    await tester.tap(find.byKey(const Key('defaults-profile-select')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$reviewPath/profile-menu.png'),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('captures remote settings with external labels', (tester) async {
    await pumpSettingsForCapture(
      tester,
      dataApiConfiguration: DataApiConfiguration.remote(
        'https://api.example.com/',
      ),
    );
    await tester.tap(find.byKey(const Key('defaults-section-data')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$reviewPath/data-remote.png'),
    );
  });

  testWidgets('captures General settings tab', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'general',
      goldenPath: 'goldens/settings-tabs/current/01-general.png',
    );
  });

  testWidgets('captures Appearance settings tab', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'appearance',
      goldenPath: 'goldens/settings-tabs/current/02-appearance.png',
    );
  });

  testWidgets('captures Keyboard shortcuts settings tab', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'shortcuts',
      goldenPath: 'goldens/settings-tabs/current/03-shortcuts.png',
    );
  });

  testWidgets('captures Security and permissions settings tab', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'security',
      goldenPath: 'goldens/settings-tabs/current/04-security.png',
    );
  });

  testWidgets('captures Data service settings tab', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'data',
      goldenPath: 'goldens/settings-tabs/current/05-data.png',
    );
  });

  testWidgets('captures dark Appearance settings tab', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'appearance',
      brightness: Brightness.dark,
      goldenPath:
          'goldens/config-refresh/adaptive/settings-dark-appearance.png',
    );
  });

  testWidgets('captures compact scaled settings layout', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'general',
      surfaceSize: const Size(540, 900),
      textScaler: const TextScaler.linear(1.25),
      goldenPath: 'goldens/config-refresh/adaptive/settings-compact-scaled.png',
    );
  });
}
