import 'package:app/features/terminal_composer/terminal_mode.dart';
import 'package:app/features/terminal_composer/terminal_mode_indicator.dart';
import 'package:app/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_review_capture.dart';
import 'visual_capture_fonts.dart';

void main() {
  setUpAll(loadVisualCaptureFonts);
  for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
    testWidgets(
      'mode menu has a platform hit target and keyboard focus on ${platform.name}',
      (tester) async {
        final key = GlobalKey();
        Offset? opened;
        await tester.pumpWidget(
          MaterialApp(
            theme: withVisualCaptureFonts(
              buildIanvsTerminalTheme(Brightness.light, platform: platform),
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: key,
                  child: Builder(
                    builder: (context) => Material(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TerminalModeIndicator(
                              state: const TerminalModeState(
                                notice: TerminalModeNotice.blocksAvailable,
                              ),
                              color: context.appTheme.accent,
                              onOpenMenu: (position) => opened = position,
                            ),
                            for (final size in AppActionSize.values)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: AppActionButton(
                                  size: size,
                                  label: switch (size) {
                                    AppActionSize.dense => '紧凑',
                                    AppActionSize.compact => '标准',
                                    AppActionSize.regular => '常规',
                                  },
                                  onPressed: () {},
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final target = find.byType(IconButton);
        expect(
          tester.getSize(target).height,
          greaterThanOrEqualTo(platform == TargetPlatform.iOS ? 44 : 28),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(opened, isNotNull);
        await captureUiReview(
          tester,
          key,
          '${platform.name}-light-mode-controls',
        );
      },
    );
  }
}
