import 'dart:async';

import 'package:flutter/foundation.dart';

import 'recording_library_state.dart';
import 'sampled_recording_library.dart';

final class RecordingLibraryController extends ChangeNotifier {
  RecordingLibraryController({required this._library});

  final SampledRecordingLibrary Function() _library;

  RecordingLibraryState _state = const RecordingLibraryState.initial();
  RecordingLibraryState get state => _state;

  bool _reloadRequested = false;
  bool _disposed = false;

  Future<void> load() async {
    if (_disposed) return;
    if (_state.loading) {
      _reloadRequested = true;
      return;
    }
    _setState(_state.copyWith(loading: true, loadError: null));
    var nextEntries = _state.entries;
    Object? nextError;
    try {
      final loaded = await _library().listRecordings();
      nextEntries = List<SampledRecordingEntry>.unmodifiable(loaded);
    } on Object catch (error) {
      nextError = error;
    }
    if (_disposed) return;
    _setState(
      RecordingLibraryState(
        entries: nextEntries,
        loading: false,
        loadError: nextError,
      ),
    );
    if (_reloadRequested) {
      _reloadRequested = false;
      unawaited(load());
    }
  }

  void clearLoadError() {
    if (_disposed || _state.loadError == null) return;
    _setState(_state.copyWith(loadError: null));
  }

  void _setState(RecordingLibraryState nextState) {
    _state = nextState;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _reloadRequested = false;
    super.dispose();
  }
}
