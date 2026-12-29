part of 'shell_screen.dart';

class _InstantReplayLayout extends StatefulWidget {
  const _InstantReplayLayout({
    super.key,
    this.mobile = false,
    required this.layout,
    required this.palette,
    required this.runtime,
    required this.terminalColors,
    required this.font,
    required this.cursor,
    required this.onCopyVisible,
    required this.onClear,
    required this.onExit,
  });

  final bool mobile;
  final _InstantReplayLayoutSession layout;
  final AppThemeTokens palette;
  final terminal.TerminalRuntimeController runtime;
  final terminal.TerminalViewportColors terminalColors;
  final terminal.TerminalFontConfig font;
  final terminal.TerminalCursorConfig cursor;
  final Future<void> Function(String text) onCopyVisible;
  final void Function(String sessionId) onClear;
  final VoidCallback onExit;

  @override
  State<_InstantReplayLayout> createState() => _InstantReplayLayoutState();
}

class _InstantReplayLayoutState extends State<_InstantReplayLayout> {
  late final terminal.TerminalViewportController _viewportController;
  late final SelectionController _selectionController;
  late final TerminalInputController _inputController;
  late final FocusNode _focusNode;
  late InstantReplayDriver _replayDriver;
  late terminal.TerminalReplayController _replayController;
  Size? _lastReplayViewportSize;
  Size _measuredReplayCellSize = terminal.terminalFallbackCellSize;
  String _searchQuery = '';
  int _searchResultCount = 0;
  int _activeSearchMatchIndex = 0;
  List<terminal.TerminalSearchMatch> _activeSearchMatches = const [];
  List<_InstantReplaySearchHit> _searchHits = const <_InstantReplaySearchHit>[];
  bool _isReplayDockDragging = false;

  InstantReplayFrame? get _activeFrame => _replayDriver.activeFrame;

  @override
  void initState() {
    super.initState();
    _viewportController = terminal.TerminalViewportController();
    _selectionController = SelectionController();
    _focusNode = FocusNode(debugLabel: 'instant-replay-layout');
    _inputController = TerminalInputController(
      sessionId: widget.layout.sourceSessionId,
      runtime: widget.runtime,
      readFrame: () => _viewportController.frame,
      readSelection: () =>
          _selectionController.textForFrame(_viewportController.frame),
      copySelection: (text) => ClipboardBridge.copyWithFeedback(context, text),
      readClipboard: () async => '',
      readOnly: () => true,
    );
    _configureReplay();
  }

  @override
  void didUpdateWidget(covariant _InstantReplayLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.layout.frames.length != oldWidget.layout.frames.length ||
        widget.layout.sourceSessionId != oldWidget.layout.sourceSessionId) {
      _replayController
        ..removeListener(_handleReplayChanged)
        ..dispose();
      _configureReplay();
    }
  }

  @override
  void dispose() {
    _replayController
      ..removeListener(_handleReplayChanged)
      ..dispose();
    _focusNode.dispose();
    _viewportController.dispose();
    _selectionController.dispose();
    super.dispose();
  }

  void _configureReplay() {
    _replayDriver = InstantReplayDriver(
      frames: widget.layout.frames,
      viewportController: _viewportController,
    );
    final semanticNavigation = _instantReplayNavigationOffsets();
    _replayController = terminal.TerminalReplayController(
      initialTimeMode: widget.mobile
          ? terminal.TerminalReplayTimeMode.realTime
          : terminal.TerminalReplayTimeMode.smart,
      driver: _replayDriver,
      navigationOffsets: semanticNavigation.isEmpty
          ? _replayDriver.sourceOffsets
          : semanticNavigation,
      smartAnchors: _replayDriver.sourceOffsets,
    )..addListener(_handleReplayChanged);
    _searchHits = _buildSearchHits(_searchQuery);
    _searchResultCount = _searchHits.length;
    _refreshSearchMatches();
  }

  List<Duration> _instantReplayNavigationOffsets() {
    return [
      for (final event in widget.layout.semanticEvents)
        if (event.kind ==
                terminal.TerminalRecordingSemanticKind.commandStarted ||
            event.kind ==
                terminal.TerminalRecordingSemanticKind.remoteSessionStarted ||
            event.kind == terminal.TerminalRecordingSemanticKind.prompt)
          _replayDriver.offsetForCapturedAt(event.capturedAt),
    ];
  }

  void _handleReplayChanged() {
    if (!mounted || _isReplayDockDragging) {
      return;
    }
    setState(_refreshSearchMatches);
  }

  void _handleDockDragStateChanged(bool dragging) {
    _isReplayDockDragging = dragging;
    if (!dragging && mounted) {
      setState(_refreshSearchMatches);
    }
  }

  void _refreshSearchMatches() {
    final frame = _activeFrame;
    if (frame == null) {
      _activeSearchMatches = const <terminal.TerminalSearchMatch>[];
      _activeSearchMatchIndex = 0;
      return;
    }
    _activeSearchMatches = _matchesForFrame(frame, _searchQuery);
    _activeSearchMatchIndex = _activeSearchMatches.isEmpty
        ? 0
        : _activeSearchMatchIndex.clamp(0, _activeSearchMatches.length - 1);
  }

  void _updateSearch(String query) {
    _searchQuery = query;
    _activeSearchMatchIndex = 0;
    _searchHits = _buildSearchHits(query);
    _searchResultCount = _searchHits.length;
    final firstHit = _searchHits.firstOrNull;
    if (firstHit != null) {
      _activeSearchMatchIndex = firstHit.matchIndex;
      _replayController.seekToSource(
        _replayDriver.offsetForFrameIndex(firstHit.firstFrameIndex),
      );
      return;
    }
    setState(_refreshSearchMatches);
  }

  List<terminal.TerminalSearchMatch> _matchesForFrame(
    InstantReplayFrame frame,
    String query,
  ) {
    final needle = query.trim();
    if (needle.isEmpty) {
      return const <terminal.TerminalSearchMatch>[];
    }
    final normalizedNeedle = needle.toLowerCase();
    final matches = <terminal.TerminalSearchMatch>[];
    for (final row in frame.snapshot.rows) {
      final normalizedText = row.text.toLowerCase();
      final textCells = terminal.TerminalTextCells.fromText(row.text);
      var start = normalizedText.indexOf(normalizedNeedle);
      while (start != -1) {
        final end = start + needle.length;
        matches.add(
          terminal.TerminalSearchMatch(
            row: row.index,
            startCol: textCells.columnForCodeUnit(start),
            endCol: textCells.columnForCodeUnit(end),
            text: row.text.substring(start, end),
            scrollbackOffset: frame.snapshot.scrollbackOffset,
          ),
        );
        start = normalizedText.indexOf(normalizedNeedle, start + needle.length);
      }
    }
    return matches;
  }

  List<_InstantReplaySearchHit> _buildSearchHits(String query) {
    if (query.trim().isEmpty) {
      return const <_InstantReplaySearchHit>[];
    }
    final hits = <_InstantReplaySearchHit>[];
    final activeHitIndexes = <_InstantReplaySearchMatchKey, int>{};
    for (
      var frameIndex = 0;
      frameIndex < widget.layout.frames.length;
      frameIndex += 1
    ) {
      final matches = _matchesForFrame(widget.layout.frames[frameIndex], query);
      final visibleKeys = <_InstantReplaySearchMatchKey>{};
      for (var matchIndex = 0; matchIndex < matches.length; matchIndex += 1) {
        final matchKey = _searchMatchKey(matches[matchIndex]);
        visibleKeys.add(matchKey);
        final activeHitIndex = activeHitIndexes[matchKey];
        if (activeHitIndex == null) {
          activeHitIndexes[matchKey] = hits.length;
          hits.add(
            _InstantReplaySearchHit(
              firstFrameIndex: frameIndex,
              lastFrameIndex: frameIndex,
              matchIndex: matchIndex,
              matchKey: matchKey,
            ),
          );
          continue;
        }
        hits[activeHitIndex] = hits[activeHitIndex].extendThrough(frameIndex);
      }
      activeHitIndexes.removeWhere(
        (matchKey, _) => !visibleKeys.contains(matchKey),
      );
    }
    return List<_InstantReplaySearchHit>.unmodifiable(hits);
  }

  _InstantReplaySearchMatchKey _searchMatchKey(
    terminal.TerminalSearchMatch match,
  ) {
    return (
      row: match.row,
      startCol: match.startCol,
      endCol: match.endCol,
      normalizedText: match.text.toLowerCase(),
      scrollbackOffset: match.scrollbackOffset,
    );
  }

  void _moveSearchMatch(int delta) {
    if (_searchHits.isEmpty) {
      return;
    }
    final activeMatch =
        _activeSearchMatchIndex >= 0 &&
            _activeSearchMatchIndex < _activeSearchMatches.length
        ? _activeSearchMatches[_activeSearchMatchIndex]
        : null;
    final activeMatchKey = activeMatch == null
        ? null
        : _searchMatchKey(activeMatch);
    var currentIndex = activeMatchKey == null
        ? -1
        : _searchHits.indexWhere(
            (hit) => hit.contains(
              frameIndex: _replayDriver.activeIndex,
              key: activeMatchKey,
            ),
          );
    if (currentIndex == -1) {
      currentIndex = delta < 0 ? 0 : -1;
    }
    final nextIndex = (currentIndex + delta) % _searchHits.length;
    final normalizedIndex = nextIndex < 0
        ? nextIndex + _searchHits.length
        : nextIndex;
    final hit = _searchHits[normalizedIndex];
    _activeSearchMatchIndex = hit.matchIndex;
    _replayController.seekToSource(
      _replayDriver.offsetForFrameIndex(hit.firstFrameIndex),
    );
  }

  String? _searchSummary() {
    if (_searchQuery.trim().isEmpty) {
      return null;
    }
    if (_searchResultCount == 0) {
      return context.l10n.noMatchesInReplayHistory;
    }
    return context.l10n.uniqueReplayMatchCount(_searchResultCount);
  }

  List<ReplaySemanticPoint> _instantReplaySemanticPoints() {
    return [
      for (final event in widget.layout.semanticEvents)
        ReplaySemanticPoint(
          offset: _replayController.timeMap.sourceToPresentation(
            _replayDriver.offsetForCapturedAt(event.capturedAt),
          ),
          kind: event.kind,
          command: event.command,
          cwd: event.cwd,
          hostname: event.hostname,
          exitCode: event.exitCode,
          remote: event.remote,
        ),
    ];
  }

  List<InstantReplayIdleGapMarker> _idleGapMarkers() {
    final offsets = _replayDriver.sourceOffsets;
    if (offsets.length <= 1) {
      return const <InstantReplayIdleGapMarker>[];
    }
    final markers = <InstantReplayIdleGapMarker>[];
    for (var index = 1; index < offsets.length; index += 1) {
      final actualGap = offsets[index] - offsets[index - 1];
      if (actualGap > _replayController.maximumSmartGap) {
        final presentationStart = _replayController.timeMap
            .sourceToPresentation(offsets[index - 1]);
        final presentationEnd = _replayController.timeMap.sourceToPresentation(
          offsets[index],
        );
        final markerElapsed =
            presentationStart +
            Duration(
              microseconds:
                  (presentationEnd - presentationStart).inMicroseconds ~/ 2,
            );
        markers.add(
          InstantReplayIdleGapMarker(
            value: _timelineValueForDuration(markerElapsed),
            tooltip: context.l10n.idleGapValue(
              _formatReplayInterval(actualGap),
            ),
          ),
        );
      }
    }
    return markers;
  }

  Duration _durationFromTimelineValue(double value) {
    return Duration(
      microseconds: (value * Duration.microsecondsPerMillisecond).round(),
    );
  }

  double _timelineValueForDuration(Duration duration) {
    return duration.inMicroseconds / Duration.microsecondsPerMillisecond;
  }

  String _formatReplayInterval(Duration duration) {
    if (duration < const Duration(seconds: 1)) {
      return '${duration.inMilliseconds}ms';
    }
    if (duration < const Duration(minutes: 1)) {
      final seconds = duration.inMilliseconds / Duration.millisecondsPerSecond;
      final decimalPlaces = seconds >= 10 || seconds == seconds.roundToDouble()
          ? 0
          : 1;
      return '${seconds.toStringAsFixed(decimalPlaces)}s';
    }
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${minutes}m ${seconds}s';
  }

  void _fitRecordedSize(InstantReplayFrame frame) {
    unawaited(_fitRecordedSizeToFrame(frame));
  }

  Future<void> _fitRecordedSizeToFrame(InstantReplayFrame frame) async {
    final currentViewportSize = _lastReplayViewportSize;
    if (currentViewportSize == null ||
        currentViewportSize.width <= 0 ||
        currentViewportSize.height <= 0) {
      return;
    }
    final targetSize = _recordedViewportSizeFor(frame);
    await _resizeWindowBy(
      Offset(
        math.max(0, targetSize.width - currentViewportSize.width),
        math.max(0, targetSize.height - currentViewportSize.height),
      ),
    );
  }

  Size _recordedViewportSizeFor(InstantReplayFrame frame) {
    const viewportPadding = 20.0;
    final gridSize = Size(
      frame.snapshot.viewportCols * _measuredReplayCellSize.width +
          viewportPadding,
      frame.snapshot.viewportRows * _measuredReplayCellSize.height +
          viewportPadding,
    );
    final logicalSize = frame.viewportLogicalSize;
    if (logicalSize == null ||
        logicalSize.width <= 0 ||
        logicalSize.height <= 0) {
      return gridSize;
    }
    return Size(
      math.max(logicalSize.width, gridSize.width),
      math.max(logicalSize.height, gridSize.height),
    );
  }

  Future<void> _resizeWindowBy(Offset delta) async {
    if (delta.dx == 0 && delta.dy == 0) {
      return;
    }
    await WindowBridge.resizeBy(widthDelta: delta.dx, heightDelta: delta.dy);
  }

  Future<void> _copySelection() async {
    final selectedText = _selectionController.textForFrame(
      _viewportController.frame,
    );
    if (selectedText.trim().isEmpty) {
      return;
    }
    await ClipboardBridge.copyWithFeedback(context, selectedText);
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final activeFrame = _activeFrame;
    final recordedViewportSize = activeFrame == null
        ? null
        : _recordedViewportSizeFor(activeFrame);
    Widget replayControls() {
      final liveFrame = _activeFrame;
      final replayState = _replayController.state;
      final frameLabel = liveFrame == null
          ? context.l10n.noReplayFrames
          : context.l10n.recordedAtDimensions(
              liveFrame.snapshot.viewportCols,
              liveFrame.snapshot.viewportRows,
            );
      final hasMultipleFrames = widget.layout.frames.length > 1;
      final canPlay = liveFrame != null && hasMultipleFrames;
      return InstantReplayLayoutControls(
        key: const Key('instant-replay-controls'),
        sourceLabel: widget.layout.sourceLabel,
        frameLabel: frameLabel,
        retentionFrameLimit: widget.layout.retentionFrameLimit,
        frameCount: widget.layout.frames.length,
        timelineValue: _timelineValueForDuration(
          replayState.presentationPosition,
        ),
        timelineMax: math.max(
          _timelineValueForDuration(replayState.presentationDuration),
          hasMultipleFrames ? 1.0 : 0.0,
        ),
        changeMarkerValues: [
          for (final offset in _replayDriver.sourceOffsets)
            _timelineValueForDuration(
              _replayController.timeMap.sourceToPresentation(offset),
            ),
        ],
        idleGapMarkers: _idleGapMarkers(),
        semanticPoints: _instantReplaySemanticPoints(),
        position: replayState.presentationPosition,
        duration: replayState.presentationDuration,
        sourcePosition: replayState.sourcePosition,
        sourceDuration: replayState.sourceDuration,
        activeFrame: liveFrame,
        isPlaying: replayState.isPlaying,
        playbackSpeed: replayState.speed,
        timeMode: replayState.timeMode,
        onFitRecordedSize: liveFrame == null
            ? null
            : () => _fitRecordedSize(liveFrame),
        onExit: widget.onExit,
        onStepBack: _replayController.canStepPrevious
            ? _replayController.stepPrevious
            : null,
        onStepForward: _replayController.canStepNext
            ? _replayController.stepNext
            : null,
        onTogglePlay: canPlay ? _replayController.togglePlayback : null,
        onSpeedChanged: _replayController.setSpeed,
        onTimeModeChanged: _replayController.setTimeMode,
        onClear: () => widget.onClear(widget.layout.sourceSessionId),
        searchSummary: _searchSummary(),
        onSearchChanged: _updateSearch,
        onSearchPrevious: _searchResultCount == 0
            ? null
            : () => _moveSearchMatch(-1),
        onSearchNext: _searchResultCount == 0
            ? null
            : () => _moveSearchMatch(1),
        onCopySelection: liveFrame == null ? null : _copySelection,
        onCopyVisible: liveFrame == null
            ? null
            : () => unawaited(widget.onCopyVisible(liveFrame.text)),
        onSliderChanged: hasMultipleFrames
            ? (value) => _replayController.seekToPresentation(
                _durationFromTimelineValue(value),
              )
            : null,
        palette: palette,
      );
    }

    Widget replayViewport() {
      return ReplayViewportFrame(
        backgroundColor: widget.terminalColors.canvasBackground,
        borderRadius: BorderRadius.circular(palette.radius.md),
        child: activeFrame == null
            ? Center(
                child: Text(
                  context.l10n.noReplayFramesCapturedYet,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: palette.textSubtle),
                ),
              )
            : TerminalViewport(
                key: const Key('instant-replay-viewport'),
                focusNode: _focusNode,
                controller: _viewportController,
                selectionController: _selectionController,
                inputController: _inputController,
                contentPadding: const EdgeInsets.all(10),
                colors: widget.terminalColors,
                useFrameDefaultColors: false,
                font: widget.font,
                cursor: widget.cursor,
                altClickMovesCursor: false,
                copyOnSelect: false,
                onMeasuredCellSizeChanged: (cellSize) {
                  if (_measuredReplayCellSize == cellSize) {
                    return;
                  }
                  setState(() {
                    _measuredReplayCellSize = cellSize;
                  });
                },
                searchMatches: _activeSearchMatches,
                activeSearchMatchIndex: _activeSearchMatches.isEmpty
                    ? -1
                    : _activeSearchMatchIndex,
                searchHighlightStyle: terminal.TerminalSearchHighlightStyle(
                  activeFill: palette.accent.withValues(alpha: 0.34),
                  inactiveFill: palette.warning.withValues(alpha: 0.22),
                  activeBorder: palette.accent.withValues(alpha: 0.82),
                  radius: 3,
                ),
                onHostKeyEvent: (event) {
                  if (event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.escape) {
                    widget.onExit();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                onScrollLines: (_) {},
                onScrollToOffset: (_) {},
                onOpenLink: (url) =>
                    unawaited(WindowBridge.openExternalUrl(url)),
              ),
      );
    }

    if (context.usesMobileNavigation) {
      return MobileReplayPlayer(
        controller: _replayController,
        title: widget.layout.sourceLabel,
        details:
            '${context.l10n.replayRecentActivity} · ${widget.layout.frames.length}',
        viewport: replayViewport(),
        recordedViewportSize: recordedViewportSize,
        onClose: widget.onExit,
        onSearchChanged: _updateSearch,
        searchSummary: _searchSummary(),
        onSearchPrevious: _searchResultCount == 0
            ? null
            : () => _moveSearchMatch(-1),
        onSearchNext: _searchResultCount == 0
            ? null
            : () => _moveSearchMatch(1),
        onCopyVisible: activeFrame == null
            ? null
            : () => unawaited(widget.onCopyVisible(activeFrame.text)),
        onClear: () => widget.onClear(widget.layout.sourceSessionId),
      );
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onExit,
      },
      child: Semantics(
        identifier: 'instant-replay-layout',
        container: true,
        explicitChildNodes: true,
        label: context.l10n.replayRecentActivityLayout,
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: ColoredBox(
            color: palette.canvas,
            child: Padding(
              padding: EdgeInsets.all(keyboardVisible ? 4 : 12),
              child: ReplayFloatingStage(
                key: const Key('instant-replay-stage'),
                margin: keyboardVisible ? 0 : 8,
                bottomInset: MediaQuery.viewInsetsOf(context).bottom,
                recordedViewportSize: recordedViewportSize,
                viewportFitKey: const Key('instant-replay-fit'),
                viewportContentKey: const Key('instant-replay-fit-content'),
                floatingDockKey: const Key('instant-replay-floating-dock'),
                dragHandleKey: const Key('instant-replay-dock-drag-handle'),
                dragHandleColor: palette.textMuted,
                onAvailableSizeChanged: (size) {
                  _lastReplayViewportSize = size;
                },
                onDockDragStateChanged: _handleDockDragStateChanged,
                viewport: replayViewport(),
                dock: ListenableBuilder(
                  listenable: _replayController,
                  builder: (context, _) => replayControls(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
