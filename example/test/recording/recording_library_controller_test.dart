import 'dart:async';
import 'dart:io';

import 'package:app/features/recording/recording_library_controller.dart';
import 'package:app/features/recording/recording_library_state.dart';
import 'package:app/features/recording/sampled_recording_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ianvs_terminal/ianvs_terminal.dart';

SampledRecordingEntry _entry(String id) => SampledRecordingEntry(
  id: id,
  path: '/tmp/$id.trailrec',
  displayName: 'Recording $id',
  createdAtUtc: DateTime.utc(2026, 12, 25),
  duration: const Duration(seconds: 3),
  state: 'finished',
  sessionId: 's1',
  keep: false,
);

final class _FakeRecordingLibrary extends SampledRecordingLibrary {
  _FakeRecordingLibrary(this._handler)
    : super(
        files: _UnusedRecordingFiles(),
        directoryResolver: () async => Directory.systemTemp,
      );

  final Future<List<SampledRecordingEntry>> Function() _handler;
  int calls = 0;

  @override
  Future<List<SampledRecordingEntry>> listRecordings() {
    calls++;
    return _handler();
  }
}

final class _UnusedRecordingFiles implements RecordingFileApi {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('initial state is empty, idle, and without load error', () {
    final controller = RecordingLibraryController(
      library: () => _FakeRecordingLibrary(() async => const []),
    );
    addTearDown(controller.dispose);

    expect(controller.state.entries, isEmpty);
    expect(controller.state.loading, isFalse);
    expect(controller.state.loadError, isNull);
    expect(
      () => controller.state.entries.add(_entry('nope')),
      throwsUnsupportedError,
    );
  });

  test('publishes an unmodifiable snapshot of loaded entries', () async {
    final mutable = <SampledRecordingEntry>[_entry('a')];
    final controller = RecordingLibraryController(
      library: () => _FakeRecordingLibrary(() async => mutable),
    );
    addTearDown(controller.dispose);

    final notifications = <bool>[];
    controller.addListener(() => notifications.add(controller.state.loading));

    await controller.load();
    mutable.add(_entry('b'));

    expect(notifications, <bool>[true, false]);
    expect(controller.state.entries.map((e) => e.id), <String>['a']);
    expect(controller.state.loadError, isNull);
    expect(
      () => controller.state.entries.add(_entry('c')),
      throwsUnsupportedError,
    );
  });

  test(
    'preserves existing entries on failure and clears error on retry',
    () async {
      var fail = false;
      final controller = RecordingLibraryController(
        library: () => _FakeRecordingLibrary(() async {
          if (fail) {
            throw const FileSystemException('disk offline');
          }
          return <SampledRecordingEntry>[_entry('a')];
        }),
      );
      addTearDown(controller.dispose);

      await controller.load();
      expect(controller.state.entries.map((e) => e.id), <String>['a']);

      fail = true;
      await controller.load();
      expect(controller.state.loading, isFalse);
      expect(controller.state.entries.map((e) => e.id), <String>['a']);
      expect(controller.state.loadError, isA<FileSystemException>());

      fail = false;
      await controller.load();
      expect(controller.state.loading, isFalse);
      expect(controller.state.entries.map((e) => e.id), <String>['a']);
      expect(controller.state.loadError, isNull);
    },
  );

  test(
    'coalesces concurrent load requests into one follow-up reload',
    () async {
      final first = Completer<List<SampledRecordingEntry>>();
      final second = Completer<List<SampledRecordingEntry>>();
      late _FakeRecordingLibrary fake;
      fake = _FakeRecordingLibrary(() {
        if (fake.calls == 1) return first.future;
        return second.future;
      });
      final controller = RecordingLibraryController(library: () => fake);
      addTearDown(controller.dispose);

      final notifications = <RecordingLibraryState>[];
      controller.addListener(() => notifications.add(controller.state));

      final load1 = controller.load();
      await controller.load();
      await controller.load();
      expect(fake.calls, 1);

      first.complete(<SampledRecordingEntry>[_entry('first')]);
      await load1;
      expect(fake.calls, 2);

      second.complete(<SampledRecordingEntry>[_entry('second')]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.loading, isFalse);
      expect(controller.state.entries.map((e) => e.id), <String>['second']);
      expect(controller.state.loadError, isNull);
      expect(notifications.map((s) => s.loading), <bool>[
        true,
        false,
        true,
        false,
      ]);
    },
  );

  test(
    'failed load with pending reload still triggers the follow-up reload',
    () async {
      final first = Completer<List<SampledRecordingEntry>>();
      final second = Completer<List<SampledRecordingEntry>>();
      late _FakeRecordingLibrary fake;
      fake = _FakeRecordingLibrary(() {
        if (fake.calls == 1) return first.future;
        return second.future;
      });
      final controller = RecordingLibraryController(library: () => fake);
      addTearDown(controller.dispose);

      final load1 = controller.load();
      await controller.load();
      expect(fake.calls, 1);

      first.completeError(const FileSystemException('transient'));
      await load1;
      expect(fake.calls, 2);

      second.complete(<SampledRecordingEntry>[_entry('recovered')]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.loading, isFalse);
      expect(controller.state.loadError, isNull);
      expect(controller.state.entries.map((e) => e.id), <String>['recovered']);
    },
  );

  test('clearLoadError preserves entries and is a no-op when null', () async {
    var fail = false;
    final controller = RecordingLibraryController(
      library: () => _FakeRecordingLibrary(() async {
        if (fail) throw StateError('boom');
        return <SampledRecordingEntry>[_entry('keep')];
      }),
    );
    addTearDown(controller.dispose);

    await controller.load();
    fail = true;
    await controller.load();
    expect(controller.state.loadError, isA<StateError>());

    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.clearLoadError();
    expect(controller.state.loadError, isNull);
    expect(controller.state.entries.map((e) => e.id), <String>['keep']);
    expect(notifications, 1);

    controller.clearLoadError();
    expect(notifications, 1);
  });

  test(
    'dispose cancels pending reload and ignores late async completion',
    () async {
      final pending = Completer<List<SampledRecordingEntry>>();
      final fake = _FakeRecordingLibrary(() => pending.future);
      final controller = RecordingLibraryController(library: () => fake);

      var notifications = 0;
      controller.addListener(() => notifications++);

      final load1 = controller.load();
      await controller.load();
      expect(notifications, 1);
      expect(fake.calls, 1);

      controller.dispose();
      pending.complete(<SampledRecordingEntry>[_entry('late')]);
      await load1;
      await Future<void>.delayed(Duration.zero);

      expect(fake.calls, 1);
      expect(notifications, 1);
      expect(controller.state.entries, isEmpty);
    },
  );
}
