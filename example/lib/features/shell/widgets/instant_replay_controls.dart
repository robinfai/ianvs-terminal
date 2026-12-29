import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../ui/app_ui.dart';
import '../../terminal/terminal.dart' as terminal;
import '../instant_replay_store.dart';
import 'replay_timeline.dart';

final class InstantReplayIdleGapMarker {
  const InstantReplayIdleGapMarker({
    required this.value,
    required this.tooltip,
  });

  final double value;
  final String tooltip;
}

class InstantReplayLayoutControls extends StatelessWidget {
  const InstantReplayLayoutControls({
    super.key,
    required this.sourceLabel,
    required this.frameLabel,
    required this.retentionFrameLimit,
    required this.frameCount,
    required this.timelineValue,
    required this.timelineMax,
    required this.changeMarkerValues,
    required this.idleGapMarkers,
    required this.semanticPoints,
    required this.position,
    required this.duration,
    required this.sourcePosition,
    required this.sourceDuration,
    required this.activeFrame,
    required this.isPlaying,
    required this.playbackSpeed,
    required this.timeMode,
    required this.onFitRecordedSize,
    required this.onExit,
    required this.onStepBack,
    required this.onStepForward,
    required this.onTogglePlay,
    required this.onSpeedChanged,
    required this.onTimeModeChanged,
    required this.onClear,
    required this.searchSummary,
    required this.onSearchChanged,
    required this.onSearchPrevious,
    required this.onSearchNext,
    required this.onCopySelection,
    required this.onCopyVisible,
    required this.onSliderChanged,
    required this.palette,
  });

  final String sourceLabel;
  final String frameLabel;
  final int retentionFrameLimit;
  final int frameCount;
  final double timelineValue;
  final double timelineMax;
  final List<double> changeMarkerValues;
  final List<InstantReplayIdleGapMarker> idleGapMarkers;
  final List<ReplaySemanticPoint> semanticPoints;
  final Duration position;
  final Duration duration;
  final Duration sourcePosition;
  final Duration sourceDuration;
  final InstantReplayFrame? activeFrame;
  final bool isPlaying;
  final double playbackSpeed;
  final terminal.TerminalReplayTimeMode timeMode;
  final VoidCallback? onFitRecordedSize;
  final VoidCallback onExit;
  final VoidCallback? onStepBack;
  final VoidCallback? onStepForward;
  final VoidCallback? onTogglePlay;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<terminal.TerminalReplayTimeMode> onTimeModeChanged;
  final VoidCallback onClear;
  final String? searchSummary;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback? onSearchPrevious;
  final VoidCallback? onSearchNext;
  final Future<void> Function()? onCopySelection;
  final VoidCallback? onCopyVisible;
  final ValueChanged<double>? onSliderChanged;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    final frame = activeFrame;
    final timestamp = frame?.capturedAt;
    final frameDetail = timestamp == null
        ? frameLabel
        : '$frameLabel • ${_frameTimeLabel(timestamp)}';
    final playbackControls = _InstantReplayPlaybackControls(
      isPlaying: isPlaying,
      speed: playbackSpeed,
      timeMode: timeMode,
      onStepBack: onStepBack,
      onTogglePlay: onTogglePlay,
      onStepForward: onStepForward,
      onSpeedChanged: onSpeedChanged,
      onTimeModeChanged: onTimeModeChanged,
      palette: palette,
    );
    final actions = _InstantReplayActionControls(
      activeFrame: frame,
      frameCount: frameCount,
      onFitRecordedSize: onFitRecordedSize,
      onCopyVisible: onCopyVisible,
      onCopySelection: onCopySelection,
      onClear: onClear,
      onExit: onExit,
      includeClose: true,
      palette: palette,
    );
    final keyboardActions = _InstantReplayControlButton(
      tooltip: context.l10n.closeReplay,
      onPressed: onExit,
      icon: Icons.close_rounded,
      palette: palette,
    );
    final header = _InstantReplayControlHeader(
      sourceLabel: sourceLabel,
      frameDetail: frameDetail,
      retentionPolicyLabel: retentionFrameLimit <= 0
          ? context.l10n.retentionDisabled
          : context.l10n.retainsLatestFrames(retentionFrameLimit),
      palette: palette,
    );
    final timeline = ReplaySemanticTimeline(
      timelineKey: const Key('instant-replay-timeline'),
      effectsKey: const Key('instant-replay-timeline-effects'),
      changeMarkerKey: const Key('instant-replay-change-marker'),
      idleMarkerKey: const Key('instant-replay-idle-marker'),
      quietTrackKey: const Key('instant-replay-quiet-track'),
      value: timelineValue,
      max: timelineMax <= 0 ? 1 : timelineMax,
      position: position,
      duration: duration,
      displayPosition: sourcePosition,
      displayDuration: sourceDuration,
      points: semanticPoints,
      markers: [
        for (final value in changeMarkerValues)
          ReplayTimelineMarker(
            value: value,
            kind: ReplayTimelineMarkerKind.output,
            tooltip: context.l10n.terminalChanged,
          ),
        for (final marker in idleGapMarkers)
          ReplayTimelineMarker(
            value: marker.value,
            kind: ReplayTimelineMarkerKind.idle,
            tooltip: marker.tooltip,
          ),
      ],
      onChanged: onSliderChanged,
      palette: palette,
    );
    final search = _InstantReplaySearchControls(
      enabled: frameCount > 0,
      searchSummary: searchSummary,
      onSearchChanged: onSearchChanged,
      onSearchPrevious: onSearchPrevious,
      onSearchNext: onSearchNext,
      palette: palette,
    );
    return Semantics(
      identifier: 'instant-replay-controls',
      container: true,
      explicitChildNodes: true,
      label: context.l10n.replayControlsRecentActivity,
      child: ReplayDockLayout(
        timeline: timeline,
        metadata: header,
        transport: playbackControls,
        search: search,
        actions: actions,
        keyboardActions: keyboardActions,
        palette: palette,
      ),
    );
  }

  static String _frameTimeLabel(DateTime timestamp) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${twoDigits(timestamp.hour)}:${twoDigits(timestamp.minute)}:${twoDigits(timestamp.second)}';
  }
}

class _InstantReplayControlHeader extends StatelessWidget {
  const _InstantReplayControlHeader({
    required this.sourceLabel,
    required this.frameDetail,
    required this.retentionPolicyLabel,
    required this.palette,
  });

  final String sourceLabel;
  final String frameDetail;
  final String retentionPolicyLabel;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ReplaySourceMark(
          palette: palette,
          sourceLabel: context.l10n.recentActivity,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$sourceLabel • $frameDetail',
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: palette.textSubtle,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                retentionPolicyLabel,
                key: const Key('instant-replay-retention-policy'),
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InstantReplayPlaybackControls extends StatelessWidget {
  const _InstantReplayPlaybackControls({
    required this.isPlaying,
    required this.speed,
    required this.timeMode,
    required this.onStepBack,
    required this.onTogglePlay,
    required this.onStepForward,
    required this.onSpeedChanged,
    required this.onTimeModeChanged,
    required this.palette,
  });

  Key get speedKey => const Key('instant-replay-speed');
  Key get timeModeKey => const Key('instant-replay-time-mode');
  final bool isPlaying;
  final double speed;
  final terminal.TerminalReplayTimeMode timeMode;
  final VoidCallback? onStepBack;
  final VoidCallback? onTogglePlay;
  final VoidCallback? onStepForward;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<terminal.TerminalReplayTimeMode> onTimeModeChanged;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _InstantReplayControlButton(
          tooltip: context.l10n.stepBackInReplay,
          onPressed: onStepBack,
          icon: Icons.skip_previous_rounded,
          palette: palette,
        ),
        const SizedBox(width: 4),
        _InstantReplayControlButton(
          tooltip: isPlaying
              ? context.l10n.pauseReplay
              : context.l10n.playReplay,
          onPressed: onTogglePlay,
          icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          active: isPlaying,
          palette: palette,
        ),
        const SizedBox(width: 4),
        _InstantReplayControlButton(
          tooltip: context.l10n.stepForwardInReplay,
          onPressed: onStepForward,
          icon: Icons.skip_next_rounded,
          palette: palette,
        ),
        const SizedBox(width: 4),
        _ReplaySpeedControl(
          key: speedKey,
          speed: speed,
          onSpeedChanged: onSpeedChanged,
          palette: palette,
        ),
        const SizedBox(width: 4),
        _ReplayTimeModeControl(
          key: timeModeKey,
          mode: timeMode,
          onChanged: onTimeModeChanged,
          palette: palette,
        ),
      ],
    );
  }
}

const _replayPlaybackSpeeds = <double>[0.25, 0.5, 1, 2, 4];

class _ReplaySpeedControl extends StatelessWidget {
  const _ReplaySpeedControl({
    super.key,
    required this.speed,
    required this.onSpeedChanged,
    required this.palette,
  });

  final double speed;
  final ValueChanged<double> onSpeedChanged;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    final controlExtent = _instantReplayControlExtent(context);
    final speedLabel = speed == speed.roundToDouble()
        ? speed.toInt().toString()
        : speed.toString();
    return Semantics(
      label: context.l10n.playbackSpeedValue(speedLabel),
      button: true,
      child: PopupMenuButton<double>(
        popUpAnimationStyle: appDialogAnimation(context),
        tooltip: context.l10n.playbackSpeed,
        onSelected: onSpeedChanged,
        itemBuilder: (context) => [
          for (final item in _replayPlaybackSpeeds)
            PopupMenuItem(
              value: item,
              child: Text(
                '${item == item.roundToDouble() ? item.toInt() : item}×',
              ),
            ),
        ],
        child: Container(
          height: controlExtent,
          constraints: BoxConstraints(minWidth: math.max(46, controlExtent)),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: palette.canvas.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(palette.radius.md),
            border: Border.all(
              color: palette.borderStrong.withValues(alpha: 0.54),
            ),
          ),
          child: Text(
            '$speedLabel×',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: palette.textSubtle,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReplayTimeModeControl extends StatelessWidget {
  const _ReplayTimeModeControl({
    super.key,
    required this.mode,
    required this.onChanged,
    required this.palette,
  });

  final terminal.TerminalReplayTimeMode mode;
  final ValueChanged<terminal.TerminalReplayTimeMode> onChanged;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    final controlExtent = _instantReplayControlExtent(context);
    final label = switch (mode) {
      terminal.TerminalReplayTimeMode.realTime => context.l10n.realTimeShort,
      terminal.TerminalReplayTimeMode.smart => context.l10n.smartTimeShort,
    };
    return Semantics(
      label: context.l10n.replayTimingValue(label),
      button: true,
      child: PopupMenuButton<terminal.TerminalReplayTimeMode>(
        popUpAnimationStyle: appDialogAnimation(context),
        tooltip: context.l10n.replayTiming,
        onSelected: onChanged,
        itemBuilder: (context) => [
          PopupMenuItem(
            value: terminal.TerminalReplayTimeMode.smart,
            child: Text(context.l10n.smartReplayTimingDescription),
          ),
          PopupMenuItem(
            value: terminal.TerminalReplayTimeMode.realTime,
            child: Text(context.l10n.realReplayTimingDescription),
          ),
        ],
        child: Container(
          height: controlExtent,
          constraints: const BoxConstraints(minWidth: 58),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: palette.canvas.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(palette.radius.md),
            border: Border.all(
              color: palette.borderStrong.withValues(alpha: 0.54),
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: palette.textSubtle,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _InstantReplayActionControls extends StatelessWidget {
  const _InstantReplayActionControls({
    required this.activeFrame,
    required this.frameCount,
    required this.onFitRecordedSize,
    required this.onCopyVisible,
    required this.onCopySelection,
    required this.onClear,
    required this.onExit,
    required this.includeClose,
    required this.palette,
  });

  final InstantReplayFrame? activeFrame;
  final int frameCount;
  final VoidCallback? onFitRecordedSize;
  final VoidCallback? onCopyVisible;
  final Future<void> Function()? onCopySelection;
  final VoidCallback onClear;
  final VoidCallback onExit;
  final bool includeClose;
  final AppThemeTokens palette;

  Widget closeButton(BuildContext context) {
    return _InstantReplayControlButton(
      tooltip: context.l10n.closeReplay,
      onPressed: onExit,
      icon: Icons.close_rounded,
      palette: palette,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _InstantReplayControlButton(
          key: const Key('instant-replay-fit-recorded-size'),
          tooltip: context.l10n.fitRecordedSize,
          onPressed: onFitRecordedSize,
          icon: Icons.fit_screen_rounded,
          palette: palette,
        ),
        _InstantReplayControlButton(
          key: const Key('instant-replay-copy-visible'),
          tooltip: context.l10n.copyVisible,
          onPressed: onCopyVisible,
          icon: Icons.copy_rounded,
          palette: palette,
        ),
        _InstantReplayControlButton(
          key: const Key('instant-replay-copy-selection'),
          tooltip: context.l10n.copySelection,
          onPressed: onCopySelection == null
              ? null
              : () => unawaited(onCopySelection!()),
          icon: Icons.select_all_rounded,
          palette: palette,
        ),
        _InstantReplayControlButton(
          key: const Key('instant-replay-clear'),
          tooltip: context.l10n.clearHistory,
          onPressed: frameCount == 0 ? null : onClear,
          icon: Icons.delete_outline_rounded,
          palette: palette,
        ),
        if (includeClose) closeButton(context),
      ],
    );
  }
}

class _InstantReplaySearchControls extends StatelessWidget {
  const _InstantReplaySearchControls({
    required this.enabled,
    required this.searchSummary,
    required this.onSearchChanged,
    required this.onSearchPrevious,
    required this.onSearchNext,
    required this.palette,
  });

  Key get searchKey => const Key('instant-replay-search');
  Key get previousKey => const Key('instant-replay-search-previous');
  Key get nextKey => const Key('instant-replay-search-next');
  final bool enabled;
  final String? searchSummary;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback? onSearchPrevious;
  final VoidCallback? onSearchNext;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    final controlExtent = _instantReplayControlExtent(context);
    final searchField = Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey != LogicalKeyboardKey.enter) {
          return KeyEventResult.ignored;
        }
        if (HardwareKeyboard.instance.isShiftPressed) {
          onSearchPrevious?.call();
        } else {
          onSearchNext?.call();
        }
        return KeyEventResult.handled;
      },
      child: TextField(
        key: searchKey,
        enabled: enabled,
        onChanged: onSearchChanged,
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        onSubmitted: (_) {
          onSearchNext?.call();
          FocusManager.instance.primaryFocus?.unfocus();
        },
        textInputAction: TextInputAction.search,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: palette.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        cursorColor: palette.accent,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded, size: 19),
          hintText: context.l10n.searchReplay,
          isDense: true,
          filled: true,
          fillColor: palette.canvas.withValues(alpha: 0.28),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(palette.radius.md),
            borderSide: BorderSide(
              color: palette.borderStrong.withValues(alpha: 0.62),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(palette.radius.md),
            borderSide: BorderSide(color: palette.accent, width: 1.5),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(palette.radius.md),
            borderSide: BorderSide(
              color: palette.border.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: controlExtent),
            child: searchField,
          ),
        ),
        const SizedBox(width: 6),
        _InstantReplayControlButton(
          key: previousKey,
          tooltip: context.l10n.previousSearchMatch,
          onPressed: onSearchPrevious,
          icon: Icons.keyboard_arrow_up_rounded,
          palette: palette,
        ),
        const SizedBox(width: 4),
        _InstantReplayControlButton(
          key: nextKey,
          tooltip: context.l10n.nextSearchMatch,
          onPressed: onSearchNext,
          icon: Icons.keyboard_arrow_down_rounded,
          active: onSearchNext != null,
          palette: palette,
        ),
        if (searchSummary != null) ...[
          const SizedBox(width: 8),
          Flexible(
            child: _SearchSummaryText(
              searchSummary: searchSummary!,
              palette: palette,
            ),
          ),
        ],
      ],
    );
  }
}

class _InstantReplayControlButton extends StatelessWidget {
  const _InstantReplayControlButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
    required this.palette,
    this.active = false,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final IconData icon;
  final AppThemeTokens palette;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final controlExtent = _instantReplayControlExtent(context);
    final enabled = onPressed != null;
    final background = active
        ? palette.accent
        : palette.canvas.withValues(alpha: 0.18);
    final foreground = !enabled
        ? palette.textSubtle.withValues(alpha: 0.54)
        : active
        ? palette.canvas
        : palette.textSubtle;
    final borderColor = active
        ? palette.accent.withValues(alpha: 0.68)
        : palette.borderStrong.withValues(alpha: 0.54);

    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 19, semanticLabel: tooltip),
      style: ButtonStyle(
        fixedSize: WidgetStatePropertyAll(Size.square(controlExtent)),
        minimumSize: WidgetStatePropertyAll(Size.square(controlExtent)),
        maximumSize: WidgetStatePropertyAll(Size.square(controlExtent)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        visualDensity: VisualDensity.compact,
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return palette.canvas.withValues(alpha: 0.08);
          }
          if (states.contains(WidgetState.hovered) && !active) {
            return palette.accent.withValues(alpha: 0.14);
          }
          return background;
        }),
        foregroundColor: WidgetStatePropertyAll(foreground),
        overlayColor: WidgetStatePropertyAll(
          palette.accent.withValues(alpha: active ? 0.20 : 0.12),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(palette.radius.md),
            side: BorderSide(color: borderColor),
          ),
        ),
      ),
    );
  }
}

double _instantReplayControlExtent(BuildContext context) {
  return switch (Theme.of(context).platform) {
    TargetPlatform.iOS || TargetPlatform.android => 44,
    _ => 36,
  };
}

class _SearchSummaryText extends StatelessWidget {
  const _SearchSummaryText({
    required this.searchSummary,
    required this.palette,
  });

  final String searchSummary;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    return Text(
      searchSummary,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: palette.textSubtle,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _ReplaySourceMark extends StatelessWidget {
  const _ReplaySourceMark({required this.palette, required this.sourceLabel});

  final AppThemeTokens palette;
  final String sourceLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.replaySource(sourceLabel),
      container: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(palette.radius.md),
              border: Border.all(color: palette.accent.withValues(alpha: 0.34)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Icon(
                Icons.replay_rounded,
                size: 17,
                color: palette.accent,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            context.l10n.replay,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.overlay,
              borderRadius: BorderRadius.circular(palette.radius.sm),
              border: Border.all(color: palette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              child: Text(
                sourceLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.textSubtle,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
