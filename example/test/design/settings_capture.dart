import 'package:app/data/configuration/data_api_configuration.dart';
import 'package:app/features/config/local_terminal_config_models.dart';
import 'package:app/features/preferences/app_preferences_models.dart';
import 'package:app/features/profiles/profile_models.dart';
import 'package:app/features/shell/defaults_appearance_dialog.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/ui/foundation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visual_capture_fonts.dart';

const _surfaceSize = Size(1440, 1024);

Future<void> pumpSettingsForCapture(
  WidgetTester tester, {
  Size surfaceSize = _surfaceSize,
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
  DataApiConfiguration dataApiConfiguration =
      const DataApiConfiguration.disabled(),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = surfaceSize;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final profile = defaultTerminalProfile();
  final baseTheme = buildIanvsTerminalTheme(
    brightness,
    platform: TargetPlatform.macOS,
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: withVisualCaptureFonts(baseTheme),
      home: Scaffold(
        body: DefaultsAndAppearanceDialog(
          profiles: [profile],
          configuredDefaultProfileId: profile.id,
          effectiveDefaultProfileId: profile.id,
          themeMode: TerminalThemeMode.system,
          languageMode: TerminalLanguageMode.system,
          terminalViewportPadding:
              TerminalAppAppearance.defaultTerminalViewportPadding,
          restoreLayout: true,
          osc52Policy: LocalTerminalOsc52Policy.profile,
          openUrlPolicy: LocalTerminalOpenUrlPolicy.ask,
          requestAttentionPolicy: LocalTerminalRequestAttentionPolicy.disabled,
          reportVariableDecisions: const {},
          dataApiConfiguration: dataApiConfiguration,
          localDataApiAvailable: true,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> captureSettingsTab(
  WidgetTester tester, {
  required String tabKey,
  required String goldenPath,
  Size surfaceSize = _surfaceSize,
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await pumpSettingsForCapture(
    tester,
    surfaceSize: surfaceSize,
    brightness: brightness,
    textScaler: textScaler,
  );
  if (tabKey != 'general') {
    await tester.tap(find.byKey(Key('defaults-section-$tabKey')));
    await tester.pumpAndSettle();
  }
  await expectLater(
    find.byKey(const Key('defaults-dialog')),
    matchesGoldenFile(goldenPath),
  );
}
