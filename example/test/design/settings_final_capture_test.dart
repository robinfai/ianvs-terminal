import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'configuration_capture_binding.dart';
import 'settings_capture.dart';
import 'visual_capture_fonts.dart';

void main() {
  ConfigurationCaptureBinding();
  setUpAll(loadVisualCaptureFonts);
  for (final brightness in Brightness.values) {
    for (final section in [
      'general',
      'appearance',
      'shortcuts',
      'security',
      'data',
    ]) {
      testWidgets('settings final ${brightness.name} $section', (tester) async {
        await captureSettingsTab(
          tester,
          tabKey: section,
          brightness: brightness,
          goldenPath:
              'goldens/settings-general-20260912/renders/${brightness.name}-$section.png',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('settings final narrow scaled', (tester) async {
    await captureSettingsTab(
      tester,
      tabKey: 'general',
      surfaceSize: const Size(680, 620),
      textScaler: const TextScaler.linear(2),
      goldenPath: 'goldens/settings-general-20260912/renders/narrow-scaled.png',
    );
    expect(tester.takeException(), isNull);
  });
}
