import 'dart:async';
import 'dart:io';

import 'package:app/features/recording/sampled_recording_library.dart';
import 'package:app/features/sessions/session_controller.dart';
import 'package:ianvs_terminal/ianvs_terminal.dart';

import 'sampled_recording_backend.dart';

/// Exposes the completion of the same operations initiated by the shell UI.
class ObservedCloseController extends SessionController {
  final attempts = <Future<bool>>[];

  @override
  Future<bool> closeTab(String tabSessionId, {bool Function()? canClose}) {
    final result = super.closeTab(tabSessionId, canClose: canClose);
    attempts.add(result);
    return result;
  }

  @override
  Future<bool> closeSession(String sessionId, {bool Function()? canClose}) {
    final result = super.closeSession(sessionId, canClose: canClose);
    attempts.add(result);
    return result;
  }
}

class BlockingRecordingRepository extends SampledRecordingLibrary {
  BlockingRecordingRepository()
    : super(
        files: NoSampledFileReads(),
        directoryResolver: () async =>
            Directory.systemTemp.createTempSync('recording-close-test-'),
      );

  final saveStarted = Completer<void>();
  final allowSave = Completer<void>();
  bool rejectSave = false;

  @override
  Future<SampledRecordingRecovery> recover() async =>
      const SampledRecordingRecovery(0, 0, []);
  @override
  Future<void> applyRetention() async {}

  @override
  Future<String> finish(
    SampledRecordingClaim claim,
    SampledRecordingCaptureClient client, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!saveStarted.isCompleted) saveStarted.complete();
    await allowSave.future;
    if (rejectSave) throw StateError('Recording save cancelled');
    return super.finish(claim, client, timeout: timeout);
  }
}
