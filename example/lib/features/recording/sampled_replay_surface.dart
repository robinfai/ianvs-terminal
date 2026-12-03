import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_ui.dart';

class SampledReplayCommand {
  const SampledReplayCommand({
    required this.label,
    required this.detail,
    required this.offset,
  });
  final String label;
  final String detail;
  final Duration offset;
}

/// Native-free presentation surface, also used by widget previews.
class SampledReplaySurface extends StatefulWidget {
  const SampledReplaySurface({
    super.key,
    required this.title,
    required this.viewport,
    required this.position,
    required this.duration,
    required this.playing,
    required this.loading,
    required this.speed,
    required this.commands,
    required this.timelineLoading,
    required this.onToggle,
    required this.onSeek,
    required this.onSpeed,
    required this.onCopy,
    required this.onClose,
    required this.onFirstPage,
    this.skipIdle = false,
    this.onSkipIdle,
    this.onSearch,
    this.interrupted = false,
    this.error,
    this.timelineError,
    this.onPreviousPage,
    this.onNextPage,
  });
  final String title;
  final Widget viewport;
  final Duration position;
  final Duration duration;
  final bool playing;
  final bool loading;
  final bool skipIdle;
  final ValueChanged<bool>? onSkipIdle;
  final VoidCallback? onSearch;
  final bool interrupted;
  final double speed;
  final List<SampledReplayCommand> commands;
  final bool timelineLoading;
  final String? error;
  final String? timelineError;
  final VoidCallback onToggle;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<double> onSpeed;
  final VoidCallback onCopy;
  final VoidCallback onClose;
  final VoidCallback onFirstPage;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onNextPage;

  @override
  State<SampledReplaySurface> createState() => _SampledReplaySurfaceState();
}

class _SampledReplaySurfaceState extends State<SampledReplaySurface> {
  bool _commandsVisible = false;
  double? _scrub;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.appTheme;
    final maxMicros = widget.duration.inMicroseconds
        .clamp(1, 1 << 62)
        .toDouble();
    void step(int seconds) => widget.onSeek(
      Duration(
        microseconds: (widget.position + Duration(seconds: seconds))
            .inMicroseconds
            .clamp(0, widget.duration.inMicroseconds),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): widget.onToggle,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => step(-10),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => step(10),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_commandsVisible && MediaQuery.sizeOf(context).width < 860) {
            setState(() => _commandsVisible = false);
          } else {
            widget.onClose();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Material(
          key: const Key('recording-replay-layout'),
          color: tokens.canvas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.all(tokens.spacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.close,
                      onPressed: widget.onClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              if (widget.loading) const LinearProgressIndicator(minHeight: 2),
              if (widget.error != null)
                Padding(
                  padding: EdgeInsets.all(tokens.spacing.sm),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.error!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tokens.danger),
                    ),
                  ),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 860;
                    if (!wide && _commandsVisible) {
                      return _timeline(context, showBack: true);
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: tokens.border),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: widget.viewport,
                              ),
                            ),
                          ),
                        ),
                        if (wide && _commandsVisible)
                          SizedBox(width: 340, child: _timeline(context)),
                      ],
                    );
                  },
                ),
              ),
              _controls(context, maxMicros),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spacing.sm,
                  0,
                  tokens.spacing.sm,
                  tokens.spacing.sm,
                ),
                child: Text(
                  '${widget.interrupted ? '${l10n.sampledRecordingInterrupted} · ' : ''}${l10n.sampledRecordingDisclosure}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, double maxMicros) {
    final l10n = context.l10n;
    final tokens = context.appTheme;
    final tools = <Widget>[
      if (widget.onSearch != null)
        IconButton(
          tooltip: l10n.searchTerminalOutput,
          icon: const Icon(Icons.search),
          onPressed: widget.onSearch,
        ),
      IconButton(
        tooltip: l10n.copyVisible,
        onPressed: widget.onCopy,
        icon: const Icon(Icons.copy),
      ),
    ];
    final transport = <Widget>[
      IconButton(
        tooltip: l10n.stepBackInReplay,
        onPressed: () =>
            widget.onSeek(widget.position - const Duration(seconds: 10)),
        icon: const Icon(Icons.replay_10),
      ),
      IconButton.filled(
        style: IconButton.styleFrom(shape: const CircleBorder()),
        tooltip: widget.playing ? l10n.pauseReplay : l10n.playReplay,
        onPressed: widget.onToggle,
        icon: Icon(widget.playing ? Icons.pause : Icons.play_arrow),
      ),
      IconButton(
        tooltip: l10n.stepForwardInReplay,
        onPressed: () =>
            widget.onSeek(widget.position + const Duration(seconds: 10)),
        icon: const Icon(Icons.forward_10),
      ),
    ];
    final options = <Widget>[
      PopupMenuButton<double>(
        tooltip: l10n.playbackSpeed,
        initialValue: widget.speed,
        onSelected: widget.onSpeed,
        itemBuilder: (_) => [
          for (final speed in <double>[0.25, 0.5, 1, 2, 4])
            PopupMenuItem(value: speed, child: Text('$speed×')),
        ],
        child: Padding(
          padding: EdgeInsets.all(tokens.spacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${widget.speed}×'),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
      if (widget.onSkipIdle != null)
        FilterChip(
          label: Text(l10n.mobileSkipIdle),
          selected: widget.skipIdle,
          onSelected: widget.onSkipIdle,
        ),
      IconButton(
        tooltip: l10n.commands,
        isSelected: _commandsVisible,
        onPressed: () => setState(() => _commandsVisible = !_commandsVisible),
        icon: const Icon(Icons.list_alt),
      ),
    ];
    final position = formatRecordingPosition(
      _scrub == null
          ? widget.position
          : Duration(microseconds: _scrub!.round()),
    );
    final duration = formatRecordingPosition(widget.duration);
    final slider = Slider(
      key: const Key('sampled-recording-timeline'),
      value: (_scrub ?? widget.position.inMicroseconds.toDouble()).clamp(
        0,
        maxMicros,
      ),
      max: maxMicros,
      semanticFormatterCallback: (value) =>
          formatRecordingPosition(Duration(microseconds: value.round())),
      onChanged: (value) => setState(() => _scrub = value),
      onChangeEnd: (value) {
        setState(() => _scrub = null);
        widget.onSeek(Duration(microseconds: value.round()));
      },
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= 860 &&
            MediaQuery.textScalerOf(context).scale(14) < 22;
        if (_commandsVisible && constraints.maxWidth < 860) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (wide)
                Row(
                  children: [
                    Text(position),
                    Expanded(child: slider),
                    Text(duration),
                  ],
                )
              else
                slider,
              if (wide)
                Row(
                  children: [
                    Expanded(child: Wrap(children: tools)),
                    Row(mainAxisSize: MainAxisSize.min, children: transport),
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: options,
                      ),
                    ),
                  ],
                )
              else
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ...transport,
                    ...tools,
                    ...options,
                    Text('$position / $duration'),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _timeline(BuildContext context, {bool showBack = false}) {
    final l10n = context.l10n;
    return Column(
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (showBack)
              BackButton(
                onPressed: () => setState(() => _commandsVisible = false),
              ),
            Text(l10n.commands, style: Theme.of(context).textTheme.titleSmall),
            IconButton(
              tooltip: l10n.sampledTimelineFirst,
              onPressed: widget.timelineLoading ? null : widget.onFirstPage,
              icon: const Icon(Icons.first_page),
            ),
            IconButton(
              tooltip: l10n.sampledTimelinePrevious,
              onPressed: widget.timelineLoading ? null : widget.onPreviousPage,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: l10n.sampledTimelineNext,
              onPressed: widget.timelineLoading ? null : widget.onNextPage,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (widget.timelineLoading) const LinearProgressIndicator(),
        if (widget.timelineError != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(widget.timelineError!, maxLines: 3),
          ),
        Expanded(
          child: widget.commands.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.sampledTimelineEmpty),
                  ),
                )
              : ListView.builder(
                  itemCount: widget.commands.length,
                  itemBuilder: (context, index) {
                    final command = widget.commands[index];
                    return ListTile(
                      key: ValueKey(('sampled-command', index, command.offset)),
                      title: Text(
                        command.label,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${formatRecordingPosition(command.offset)} · ${command.detail}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        widget.onSeek(command.offset);
                        if (showBack) {
                          setState(() => _commandsVisible = false);
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

String formatRecordingPosition(Duration value) {
  final seconds = value.inSeconds;
  return '${seconds ~/ 3600}:${((seconds ~/ 60) % 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}
