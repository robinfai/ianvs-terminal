import 'sampled_recording_library.dart';

const Object _keepLoadError = Object();

final class RecordingLibraryState {
  RecordingLibraryState({
    Iterable<SampledRecordingEntry> entries = const <SampledRecordingEntry>[],
    this.loading = false,
    this.loadError,
  }) : entries = List<SampledRecordingEntry>.unmodifiable(entries);

  const RecordingLibraryState.initial()
    : entries = const <SampledRecordingEntry>[],
      loading = false,
      loadError = null;

  final List<SampledRecordingEntry> entries;
  final bool loading;
  final Object? loadError;

  RecordingLibraryState copyWith({
    Iterable<SampledRecordingEntry>? entries,
    bool? loading,
    Object? loadError = _keepLoadError,
  }) => RecordingLibraryState(
    entries: entries ?? this.entries,
    loading: loading ?? this.loading,
    loadError: identical(loadError, _keepLoadError)
        ? this.loadError
        : loadError,
  );
}
