import 'dart:io';

import 'package:app/features/profiles/profile_editor.dart';
import 'package:app/features/profiles/profile_models.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/ui/components/app_dropdown_form_field.dart';
import 'package:app/ui/foundation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'configuration_capture_binding.dart';
import 'ui_review_capture.dart';

import 'visual_capture_fonts.dart';

final GlobalKey<State<StatefulWidget>> _auditBoundary = GlobalKey();

const _surfaceSize = Size(1440, 1024);

Future<void> _pumpProfileEditor(
  WidgetTester tester, {
  Size surfaceSize = _surfaceSize,
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = surfaceSize;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final baseTheme = buildIanvsTerminalTheme(
    brightness,
    platform: TargetPlatform.macOS,
  );

  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: RepaintBoundary(key: _auditBoundary, child: child),
      ),
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: withVisualCaptureFonts(baseTheme),
      home: Scaffold(
        body: ProfileEditorDialog(initialValue: defaultTerminalProfile()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _captureTab(
  WidgetTester tester, {
  required String tabKey,
  required String goldenName,
  Size surfaceSize = _surfaceSize,
  Brightness brightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
  String? goldenPath,
}) async {
  await _pumpProfileEditor(
    tester,
    surfaceSize: surfaceSize,
    brightness: brightness,
    textScaler: textScaler,
  );
  if (tabKey != 'general') {
    await tester.tap(
      find.byKey(Key('profile-editor-nav-$tabKey'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
  }
  await expectLater(
    find.byKey(const Key('profile-editor-dialog')),
    matchesGoldenFile(
      goldenPath ?? 'goldens/profile-tabs/current/$goldenName.png',
    ),
  );
}

void main() {
  ConfigurationCaptureBinding();

  setUpAll(() => loadVisualCaptureFonts(productionIcons: true));

  testWidgets('audit Chinese profile field search and structured rule editor', (
    tester,
  ) async {
    await _pumpProfileEditor(tester);
    final search = find.byKey(const Key('profile-editor-section-search'));
    await tester.enterText(search, '光标');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('profile-editor-nav-appearance')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('profile-editor-nav-automation')),
      findsNothing,
    );
    await captureUiReview(tester, _auditBoundary, 'macOS-light-profile-search');
    await tester.enterText(search, '触发器');
    await tester.pumpAndSettle();
    await tester.tap(find.text('逐条编辑').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加规则'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(AppDropdownFormField<String>).hitTestable();
    final pattern = find.byType(TextFormField).last;
    expect(
      tester.getTopLeft(pattern).dy - tester.getBottomLeft(dropdown).dy,
      12,
    );
    await captureUiReview(tester, _auditBoundary, 'macOS-light-profile-rule');
    await tester.enterText(find.byType(TextFormField).last, 'ready');
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(find.text('ready => notify'), findsOneWidget);
  });

  if (!Platform.isMacOS) {
    test(
      'profile tab visual captures require macOS rendering',
      () {},
      skip: true,
    );
    return;
  }

  testWidgets('captures General profile tab', (tester) async {
    await _captureTab(tester, tabKey: 'general', goldenName: '01-general');
  });

  testWidgets('captures Startup profile tab', (tester) async {
    await _captureTab(tester, tabKey: 'startup', goldenName: '02-startup');
  });

  testWidgets('captures Terminal profile tab', (tester) async {
    await _captureTab(tester, tabKey: 'terminal', goldenName: '03-terminal');
  });

  testWidgets('captures Appearance profile tab', (tester) async {
    await _captureTab(
      tester,
      tabKey: 'appearance',
      goldenName: '04-appearance',
    );
  });

  testWidgets('captures Keys profile tab', (tester) async {
    await _captureTab(tester, tabKey: 'keys', goldenName: '05-keys');
  });

  testWidgets('captures Automation profile tab', (tester) async {
    await _captureTab(
      tester,
      tabKey: 'automation',
      goldenName: '06-automation',
    );
  });

  testWidgets('captures Advanced profile tab', (tester) async {
    await _captureTab(tester, tabKey: 'advanced', goldenName: '07-advanced');
  });

  testWidgets('captures dark Appearance profile tab', (tester) async {
    await _captureTab(
      tester,
      tabKey: 'appearance',
      goldenName: 'profile-dark-appearance',
      brightness: Brightness.dark,
      goldenPath: 'goldens/config-refresh/adaptive/profile-dark-appearance.png',
    );
  });

  testWidgets('captures compact scaled Startup profile layout', (tester) async {
    await _captureTab(
      tester,
      tabKey: 'startup',
      goldenName: 'profile-compact-scaled',
      surfaceSize: const Size(620, 900),
      textScaler: const TextScaler.linear(1.25),
      goldenPath: 'goldens/config-refresh/adaptive/profile-compact-scaled.png',
    );
  });
}
