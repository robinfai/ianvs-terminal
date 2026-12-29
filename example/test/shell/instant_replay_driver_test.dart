import 'package:app/features/shell/instant_replay_driver.dart';
import 'package:app/features/shell/instant_replay_store.dart';
import 'package:app/features/terminal/terminal.dart' as terminal;
import 'package:flutter_test/flutter_test.dart';

InstantReplayFrame _frame({
  required DateTime capturedAt,
  required String text,
}) {
  final snapshot = terminal.TerminalFrameDiff(
    frameKind: terminal.TerminalFrameKind.snapshot,
    rows: <terminal.TerminalRow>[terminal.TerminalRow(index: 0, text: text)],
    cursor: const terminal.TerminalCursor(row: 0, col: 0, visible: true),
    viewportRows: 1,
    viewportCols: 80,
    dirtyRanges: const <terminal.TerminalDirtyRange>[
      terminal.TerminalDirtyRange(start: 0, end: 1),
    ],
    scrollbackOffset: 0,
    scrollbackMaxOffset: 0,
  );
  return InstantReplayFrame(
    sessionId: 's1',
    capturedAt: capturedAt,
    frame: snapshot,
    snapshot: snapshot,
  );
}

void main() {
  test('empty frame list keeps zero position, duration, and null frame', () {
    final viewport = terminal.TerminalViewportController();
    addTearDown(viewport.dispose);
    final driver = InstantReplayDriver(
      frames: const <InstantReplayFrame>[],
      viewportController: viewport,
    );

    expect(driver.duration, Duration.zero);
    expect(driver.position, Duration.zero);
    expect(driver.activeFrame, isNull);
    expect(driver.offsetForFrameIndex(5), Duration.zero);
    expect(
      driver.offsetForCapturedAt(DateTime.utc(2026, 12, 25)),
      Duration.zero,
    );

    driver.seekTo(const Duration(seconds: 2));
    expect(driver.position, Duration.zero);
    expect(driver.activeIndex, 0);
  });

  test('single frame initializes at index zero and duration zero', () {
    final t0 = DateTime.utc(2026, 12, 25, 10);
    final viewport = terminal.TerminalViewportController();
    addTearDown(viewport.dispose);
    final driver = InstantReplayDriver(
      frames: <InstantReplayFrame>[_frame(capturedAt: t0, text: 'A')],
      viewportController: viewport,
    );

    expect(driver.duration, Duration.zero);
    expect(driver.activeIndex, 0);
    expect(driver.activeFrame?.snapshot.rows.single.text, 'A');
  });

  test('enforces minimum 16ms gap for duplicate timestamps', () {
    final t0 = DateTime.utc(2026, 12, 25, 10);
    final viewport = terminal.TerminalViewportController();
    addTearDown(viewport.dispose);
    final driver = InstantReplayDriver(
      frames: <InstantReplayFrame>[
        _frame(capturedAt: t0, text: '0'),
        _frame(capturedAt: t0, text: '1'),
        _frame(capturedAt: t0, text: '2'),
      ],
      viewportController: viewport,
    );

    expect(driver.sourceOffsets, const <Duration>[
      Duration.zero,
      Duration(milliseconds: 16),
      Duration(milliseconds: 32),
    ]);
    expect(driver.duration, const Duration(milliseconds: 32));
  });

  test(
    'clamps negative/overflow seeks, avoids duplicate apply, and maps timestamps',
    () {
      final t0 = DateTime.utc(2026, 12, 25, 10);
      final viewport = terminal.TerminalViewportController();
      addTearDown(viewport.dispose);
      final driver = InstantReplayDriver(
        frames: <InstantReplayFrame>[
          _frame(capturedAt: t0, text: '0'),
          _frame(
            capturedAt: t0.add(const Duration(milliseconds: 100)),
            text: '1',
          ),
          _frame(
            capturedAt: t0.add(const Duration(milliseconds: 300)),
            text: '2',
          ),
        ],
        viewportController: viewport,
      );

      var notifications = 0;
      viewport.addListener(() => notifications += 1);

      driver.seekTo(const Duration(milliseconds: -50));
      expect(driver.position, Duration.zero);
      expect(driver.activeIndex, 0);
      expect(notifications, 0);

      driver.advanceTo(const Duration(milliseconds: 150));
      expect(driver.activeIndex, 1);
      expect(notifications, 1);

      driver.seekTo(const Duration(milliseconds: 180));
      expect(driver.activeIndex, 1);
      expect(notifications, 1);

      driver.seekTo(const Duration(seconds: 5));
      expect(driver.position, const Duration(milliseconds: 300));
      expect(driver.activeIndex, 2);
      expect(notifications, 2);

      driver.seekTo(const Duration(milliseconds: 99));
      expect(driver.activeIndex, 0);
      expect(notifications, 3);

      expect(
        driver.offsetForCapturedAt(t0.subtract(const Duration(seconds: 1))),
        Duration.zero,
      );
      expect(
        driver.offsetForCapturedAt(t0.add(const Duration(milliseconds: 120))),
        const Duration(milliseconds: 120),
      );
      expect(
        driver.offsetForCapturedAt(t0.add(const Duration(seconds: 10))),
        const Duration(milliseconds: 300),
      );
    },
  );
}
