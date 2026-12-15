import 'package:app/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The live banner summarizes the error. Inspect the diagnostic via its action.
Future<void> expectRecordingErrorDetails(
  WidgetTester tester,
  Finder diagnostic,
) async {
  await tester.pumpAndSettle();
  final banner = find.byKey(const Key('shell-runtime-error'));
  expect(banner, findsOneWidget);
  final details = find
      .descendant(
        of: banner,
        matching: find.byKey(const Key('shell-runtime-error-details')),
      )
      .hitTestable();
  expect(details, findsOneWidget);
  await tester.tap(details);
  await tester.pumpAndSettle();

  final dialog = find.byType(AlertDialog);
  expect(dialog, findsOneWidget);
  expect(find.descendant(of: dialog, matching: diagnostic), findsOneWidget);

  final close = find
      .descendant(
        of: dialog,
        matching: find.text(tester.element(dialog).l10n.closeDialog),
      )
      .hitTestable();
  expect(close, findsOneWidget);
  await tester.tap(close);
  await tester.pumpAndSettle();
  expect(dialog, findsNothing);
}
