import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ianvs_terminal/ianvs_terminal.dart' as terminal;

import '../../platform/clipboard_bridge.dart';
import '../../ui/app_ui.dart';
import '../terminal/terminal_input_controller.dart';
import '../terminal/terminal_viewport.dart' show TerminalViewport;
import 'replay_viewport_layout.dart';
import 'sampled_replay_controller.dart';
import 'sampled_replay_surface.dart';

class SampledRecordingPlayer extends StatefulWidget {
  const SampledRecordingPlayer({
    super.key,
    required this.recording,
    required this.onClose,
    required this.colors,
    this.initialPosition = Duration.zero,
    this.font = const terminal.TerminalFontConfig(),
    this.cursor = const terminal.TerminalCursorConfig(),
  });
  final terminal.SampledRecordingFile recording;
  final VoidCallback onClose;
  final Duration initialPosition;
  final terminal.TerminalViewportColors colors;
  final terminal.TerminalFontConfig font;
  final terminal.TerminalCursorConfig cursor;
  @override
  State<SampledRecordingPlayer> createState() => _SampledRecordingPlayerState();
}

class _SampledRecordingPlayerState extends State<SampledRecordingPlayer> {
  late final SampledReplayController _replay;
  final terminal.SelectionController _selection =
      terminal.SelectionController();
  final FocusNode _focus = FocusNode(debugLabel: 'sampled-recording-replay');
  late final TerminalInputController _input;
  Size _cellSize = terminal.terminalFallbackCellSize;

  @override
  void initState() {
    super.initState();
    _replay = SampledReplayController(widget.recording);
    _replay.viewport.addListener(_selection.clear);
    _input = TerminalInputController(
      sessionId: 'recording',
      runtime: const _ReadOnlySink(),
      readFrame: () => _replay.viewport.frame,
      readSelection: () => _selection.textForFrame(_replay.viewport.frame),
      copySelection: (text) => ClipboardBridge.copyWithFeedback(context, text),
      readClipboard: () async => '',
      readOnly: () => true,
    );
    unawaited(_replay.initialize(position: widget.initialPosition));
  }

  @override
  void dispose() {
    _replay.viewport.removeListener(_selection.clear);
    _replay.dispose();
    _selection.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
    },
    child: ListenableBuilder(
      listenable: _replay,
      builder: (context, _) {
        final frame = _replay.viewport.frame;
        final tokens = context.appTheme;
        return SampledReplaySurface(
          title: widget.recording.info.title,
          duration: _replay.duration,
          position: _replay.position,
          playing: _replay.playing,
          loading: _replay.loading,
          speed: _replay.speed,
          skipIdle: _replay.skipIdle,
          onSkipIdle: _replay.setSkipIdle,
          onSearch: () async {
            _replay.pause();
            final hit = await showDialog<Duration>(
              context: context,
              builder: (_) => _OutputSearch(recording: widget.recording),
            );
            if (mounted && hit != null) await _replay.seek(hit);
          },
          interrupted:
              widget.recording.info.completion !=
              terminal.SampledRecordingCompletion.finished,
          error: _replay.error,
          timelineError: _replay.timelineError,
          timelineLoading: _replay.timelineLoading,
          commands: [
            for (final event in _replay.events)
              SampledReplayCommand(
                label:
                    event.command ??
                    switch (event.kind) {
                      terminal.SampledTimelineKind.hookUnavailable =>
                        context.l10n.sampledHookUnavailable,
                      terminal.SampledTimelineKind.hookAvailable =>
                        context.l10n.sampledHookAvailable,
                      _ => event.hostname ?? event.cwd ?? event.contextId,
                    },
                detail: [
                  if (event.kind == terminal.SampledTimelineKind.commandStarted)
                    context.l10n.sampledCommandStarted,
                  if (event.exitCode != null)
                    context.l10n.sampledCommandExit(event.exitCode!),
                  if (event.hostname != null) event.hostname!,
                  if (event.cwd != null) event.cwd!,
                ].join(' · '),
                offset: event.offset,
              ),
          ],
          onToggle: () => _replay.playing ? _replay.pause() : _replay.play(),
          onSeek: (position) => unawaited(_replay.seek(position)),
          onSpeed: _replay.setSpeed,
          onCopy: () => unawaited(
            ClipboardBridge.copyWithFeedback(
              context,
              frame.rows.map((row) => row.text).join('\n'),
            ),
          ),
          onClose: widget.onClose,
          onFirstPage: () => unawaited(_replay.firstPage()),
          onPreviousPage: _replay.hasPreviousPage
              ? () => unawaited(_replay.previousPage())
              : null,
          onNextPage: _replay.hasNextPage
              ? () => unawaited(_replay.nextPage())
              : null,
          viewport: ReplayViewportFit(
            recordedViewportSize: frame.viewportRows > 0
                ? Size(
                    frame.viewportCols * _cellSize.width + 24,
                    frame.viewportRows * _cellSize.height + 24,
                  )
                : null,
            child: ReplayViewportFrame(
              backgroundColor: widget.colors.canvasBackground,
              borderRadius: BorderRadius.circular(tokens.radius.lg),
              child: TerminalViewport(
                key: const Key('recording-replay-viewport'),
                controller: _replay.viewport,
                selectionController: _selection,
                inputController: _input,
                focusNode: _focus,
                readOnly: true,
                onHostKeyEvent: (event) {
                  if (event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.escape) {
                    widget.onClose();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                contentPadding: const EdgeInsets.all(12),
                colors: widget.colors,
                font: widget.font,
                cursor: widget.cursor,
                altClickMovesCursor: false,
                // Match live and instant replay: appearance owns default colors,
                // while explicit sampled cell styles still come from the frame.
                useFrameDefaultColors: false,
                graphicsCache: _replay.graphics,
                onScrollLines: (_) {},
                onScrollToOffset: (_) {},
                inlineButtonEnabled: (_) => false,
                onMeasuredCellSizeChanged: (size) {
                  if (mounted && size != _cellSize) {
                    setState(() => _cellSize = size);
                  }
                },
              ),
            ),
          ),
        );
      },
    ),
  );
}

final class _OutputSearch extends StatefulWidget {
  const _OutputSearch({required this.recording});
  final terminal.SampledRecordingFile recording;
  @override
  State<_OutputSearch> createState() => _OutputSearchState();
}

class _OutputSearchState extends State<_OutputSearch> {
  String _query = '';
  List<terminal.SampledRecordingSearchHit> _hits = [];
  terminal.RecordingFileCancellation? _cancel;
  int? _next;
  bool _loading = false;
  String? _error;
  bool _searched = false;

  Future<void> _search(int cursor) async {
    _cancel?.cancel();
    final cancel = _cancel = terminal.RecordingFileCancellation();
    if (_query.trim().isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      if (cursor == 0) _hits = [];
      _next = null;
    });
    try {
      final page = await widget.recording.search(
        query: _query.trim(),
        kind: terminal.SampledRecordingSearchKind.screen,
        cursor: cursor,
        cancellation: cancel,
      );
      if (mounted && identical(_cancel, cancel)) {
        setState(() {
          _hits = page.hits;
          _next = page.nextCursor;
          _searched = true;
        });
      }
    } on Object catch (error) {
      if (mounted && identical(_cancel, cancel)) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted && identical(_cancel, cancel)) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDialogScaffold(
    title: context.l10n.searchTerminalOutput,
    width: 560,
    height: 440,
    expandBody: true,
    onClose: () => Navigator.pop(context),
    body: Column(
      children: [
        TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: MaterialLocalizations.of(context).searchFieldLabel,
            suffixIcon: IconButton(
              icon: const Icon(Icons.search),
              tooltip: MaterialLocalizations.of(context).searchFieldLabel,
              onPressed: () => _search(0),
            ),
          ),
          onChanged: (value) {
            _cancel?.cancel();
            _cancel = null;
            setState(() {
              _query = value;
              _hits = [];
              _loading = false;
              _next = null;
              _searched = false;
              _error = null;
            });
          },
          onSubmitted: (_) => _search(0),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Text(_error!),
        if (_searched && !_loading && _hits.isEmpty && _next == null)
          Text(
            Localizations.localeOf(context).languageCode == 'zh'
                ? '无匹配结果'
                : 'No matches',
          ),
        Expanded(
          child: ListView(
            children: [
              for (final hit in _hits)
                ListTile(
                  title: Text(hit.preview),
                  subtitle: Text(formatRecordingPosition(hit.offset)),
                  onTap: () => Navigator.pop(context, hit.offset),
                ),
            ],
          ),
        ),
        if (_next != null)
          TextButton(
            onPressed: () => _search(_next!),
            child: Text(context.l10n.sampledTimelineNext),
          ),
      ],
    ),
  );
}

class _ReadOnlySink implements terminal.TerminalInputSink {
  const _ReadOnlySink();
  @override
  void sendInput(String sessionId, Uint8List bytes) {}
}
