import '../terminal/terminal.dart' as terminal;
import 'instant_replay_store.dart';

final class InstantReplayDriver implements terminal.TerminalReplayDriver {
  InstantReplayDriver({
    required List<InstantReplayFrame> frames,
    required this._viewportController,
  }) : frames = List<InstantReplayFrame>.unmodifiable(frames),
       sourceOffsets = _sourceOffsetsFor(frames) {
    _applyFrameAt(Duration.zero);
  }

  final List<InstantReplayFrame> frames;
  final List<Duration> sourceOffsets;
  final terminal.TerminalViewportController _viewportController;
  bool _hasAppliedFrame = false;

  @override
  Duration position = Duration.zero;

  @override
  Duration get duration =>
      sourceOffsets.isEmpty ? Duration.zero : sourceOffsets.last;

  int activeIndex = 0;

  InstantReplayFrame? get activeFrame {
    if (frames.isEmpty) {
      return null;
    }
    return frames[activeIndex.clamp(0, frames.length - 1)];
  }

  Duration offsetForFrameIndex(int index) {
    if (sourceOffsets.isEmpty) {
      return Duration.zero;
    }
    return sourceOffsets[index.clamp(0, sourceOffsets.length - 1)];
  }

  Duration offsetForCapturedAt(DateTime capturedAt) {
    if (frames.isEmpty || !capturedAt.isAfter(frames.first.capturedAt)) {
      return Duration.zero;
    }
    final offset = capturedAt.difference(frames.first.capturedAt);
    return offset > duration ? duration : offset;
  }

  @override
  void advanceTo(Duration sourceOffset) {
    _applyFrameAt(sourceOffset);
  }

  @override
  void seekTo(Duration sourceOffset) {
    _applyFrameAt(sourceOffset);
  }

  void _applyFrameAt(Duration requestedOffset) {
    if (frames.isEmpty) {
      position = Duration.zero;
      activeIndex = 0;
      _viewportController.applySnapshot(terminal.TerminalFrameDiff.empty);
      return;
    }
    final clamped = requestedOffset < Duration.zero
        ? Duration.zero
        : requestedOffset > duration
        ? duration
        : requestedOffset;
    var nextIndex = 0;
    for (var index = 1; index < sourceOffsets.length; index += 1) {
      if (sourceOffsets[index] > clamped) {
        break;
      }
      nextIndex = index;
    }
    position = clamped;
    if (_hasAppliedFrame && activeIndex == nextIndex) {
      return;
    }
    activeIndex = nextIndex;
    _viewportController.applySnapshot(frames[nextIndex].snapshot);
    _hasAppliedFrame = true;
  }

  static List<Duration> _sourceOffsetsFor(List<InstantReplayFrame> frames) {
    if (frames.isEmpty) {
      return const <Duration>[];
    }
    final offsets = <Duration>[Duration.zero];
    for (var index = 1; index < frames.length; index += 1) {
      final actual = frames[index].capturedAt.difference(
        frames.first.capturedAt,
      );
      final minimum = offsets.last + const Duration(milliseconds: 16);
      offsets.add(actual > minimum ? actual : minimum);
    }
    return List<Duration>.unmodifiable(offsets);
  }
}
