part of 'shell_screen.dart';

class _ShellCommandMenu extends StatefulWidget {
  const _ShellCommandMenu({
    required this.launcherShortcutLabel,
    required this.newTabShortcutLabel,
    required this.searchShortcutLabel,
    required this.clearBufferShortcutLabel,
    required this.hasDefaultProfile,
    required this.hasActiveSession,
    required this.isActiveSessionSsh,
    required this.canReopenClosedTab,
    required this.isActiveSessionReadOnly,
    required this.isActiveSessionRecording,
    required this.isActiveRecordingPendingSave,
    required this.isActiveRecordingBusy,
    this.modeSelection,
    this.isActiveSessionExited = false,
  });

  final String launcherShortcutLabel;
  final String newTabShortcutLabel;
  final String searchShortcutLabel;
  final String clearBufferShortcutLabel;
  final bool hasDefaultProfile;
  final bool hasActiveSession;
  final bool isActiveSessionExited;
  final bool isActiveSessionSsh;
  final bool canReopenClosedTab;
  final bool isActiveSessionReadOnly;
  final bool isActiveSessionRecording;
  final bool isActiveRecordingPendingSave;
  final bool isActiveRecordingBusy;
  final Widget? modeSelection;

  @override
  State<_ShellCommandMenu> createState() => _ShellCommandMenuState();
}

class _ShellCommandMenuState extends State<_ShellCommandMenu> {
  final _listScroll = ScrollController();
  @override
  void dispose() {
    _listScroll.dispose();
    super.dispose();
  }

  String _query = '';
  int? _highlight;
  final _rowKeys = <TerminalActionId, GlobalKey>{};

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final maxMenuHeight =
        (MediaQuery.sizeOf(context).height -
                MediaQuery.viewInsetsOf(context).bottom -
                40)
            .clamp(0.0, MediaQuery.sizeOf(context).height * .65);
    final newTabShortcutLabel = widget.newTabShortcutLabel;
    final searchShortcutLabel = widget.searchShortcutLabel;
    final clearBufferShortcutLabel = widget.clearBufferShortcutLabel;
    final hasDefaultProfile = widget.hasDefaultProfile;
    final hasActiveSession = widget.hasActiveSession;
    final isActiveSessionSsh = widget.isActiveSessionSsh;
    final canReopenClosedTab = widget.canReopenClosedTab;
    final isActiveSessionReadOnly = widget.isActiveSessionReadOnly;
    final isActiveSessionRecording = widget.isActiveSessionRecording;
    final isActiveRecordingPendingSave = widget.isActiveRecordingPendingSave;
    final isActiveRecordingBusy = widget.isActiveRecordingBusy;

    Widget sectionLabel(String text) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: palette.textSubtle,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.24,
            ),
          ),
        ),
      );
    }

    final activeSessionRequired = context.l10n.openTerminalTabFirst;
    final defaultProfileRequired = context.l10n.noDefaultProfileConfigured;
    final closedTabRequired = context.l10n.noRecentlyClosedTab;
    final available = <TerminalActionId>[];
    final enabledEntries =
        <({TerminalActionId id, String title, String subtitle})>[];
    var commandTileTraversalOrder = 1.0;

    Widget commandTile({
      Key? key,
      required TerminalActionId actionId,
      required IconData icon,
      required String title,
      required String subtitle,
      required bool enabled,
      String? disabledReason,
      int subtitleMaxLines = 2,
      String? shortcutLabel,
      VoidCallback? onTap,
    }) {
      if (!ShellActionRegistry.commandPaletteVisible(actionId)) {
        return const SizedBox.shrink();
      }
      if (enabled) {
        enabledEntries.add((id: actionId, title: title, subtitle: subtitle));
      }
      if (!_commandMenuActionMatchesQuery(
        actionId,
        _query,
        title: title,
        subtitle: subtitle,
      )) {
        return const SizedBox.shrink();
      }

      final selected = enabled && _highlight == available.length;
      if (enabled) available.add(actionId);
      final traversalOrder = commandTileTraversalOrder;
      commandTileTraversalOrder += 1;
      return FocusTraversalOrder(
        key: _rowKeys.putIfAbsent(actionId, GlobalKey.new),
        order: NumericFocusOrder(traversalOrder),
        child: _ShellCommandTile(
          key: key,
          selected: selected,
          icon: icon,
          title: title,
          subtitle: subtitle,
          shortcutLabel: shortcutLabel,
          enabled: enabled,
          disabledReason: disabledReason,
          subtitleMaxLines: subtitleMaxLines,
          onTap: onTap,
        ),
      );
    }

    List<Widget> visibleGroup(String title, List<Widget> children) {
      if (!children.any((child) => child is FocusTraversalOrder)) {
        return const [];
      }
      return [sectionLabel(title), ...children];
    }

    final menu = Material(
      key: const Key('shell-command-menu-overlay'),
      color: Colors.transparent,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 576, maxHeight: maxMenuHeight),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.overlay,
              borderRadius: BorderRadius.circular(palette.radius.xl),
              border: Border.all(color: palette.borderStrong),
              boxShadow: palette.elevation.dialog,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ?widget.modeSelection,
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 3, 6, 5),
                      child: Semantics(
                        identifier: 'shell-command-search-field',
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(0),
                          child: Focus(
                            canRequestFocus: false,
                            onKeyEvent: (_, event) {
                              if (event is KeyUpEvent || available.isEmpty) {
                                return KeyEventResult.ignored;
                              }
                              final key = event.logicalKey;
                              if (key != LogicalKeyboardKey.arrowDown &&
                                  key != LogicalKeyboardKey.arrowUp) {
                                return KeyEventResult.ignored;
                              }
                              final delta = key == LogicalKeyboardKey.arrowDown
                                  ? 1
                                  : -1;
                              final index =
                                  ((_highlight ?? (delta > 0 ? -1 : 0)) +
                                      delta) %
                                  available.length;
                              setState(() => _highlight = index);
                              final row =
                                  _rowKeys[available[index]]?.currentContext;
                              if (row != null) {
                                unawaited(
                                  Scrollable.ensureVisible(row, alignment: .5),
                                );
                              }
                              return KeyEventResult.handled;
                            },
                            child: TextField(
                              key: const Key('shell-command-search-field'),
                              autofocus: true,
                              textInputAction: TextInputAction.search,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: palette.textPrimary),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(Icons.search_rounded),
                                hintText: context.l10n.searchActions,
                                suffixIcon: FocusTraversalOrder(
                                  order: const NumericFocusOrder(
                                    double.maxFinite,
                                  ),
                                  child: Tooltip(
                                    message: context.l10n.closeCommandPalette,
                                    child: TextButton(
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                      child: Text(
                                        context.usesMobileNavigation
                                            ? context.l10n.close
                                            : 'Esc',
                                      ),
                                    ),
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    palette.radius.lg,
                                  ),
                                ),
                              ),
                              onChanged: (value) {
                                setState(() {
                                  _query = value;
                                  _highlight = null;
                                });
                              },
                              onSubmitted: (query) {
                                if (_highlight == null &&
                                    _normalizeCommandMenuQuery(query).isEmpty) {
                                  return;
                                }
                                final matches = enabledEntries
                                    .where(
                                      (entry) => _commandMenuActionMatchesQuery(
                                        entry.id,
                                        query,
                                        title: entry.title,
                                        subtitle: entry.subtitle,
                                      ),
                                    )
                                    .map((entry) => entry.id);
                                final action = matches.elementAtOrNull(
                                  _highlight ?? 0,
                                );
                                if (action == null) return;
                                Navigator.of(context).pop(action);
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Flexible(
                      child: Scrollbar(
                        controller: _listScroll,
                        child: SingleChildScrollView(
                          controller: _listScroll,
                          padding: const EdgeInsets.fromLTRB(0, 8, 8, 16),
                          child: Column(
                            children: [
                              ...visibleGroup(context.l10n.quickActions, [
                                commandTile(
                                  key: const Key('shell-search-scrollback-top'),
                                  actionId: TerminalActionId.search,
                                  icon: Icons.search_rounded,
                                  title: context.l10n.searchTerminalOutput,
                                  subtitle: context
                                      .l10n
                                      .searchTerminalOutputDescription,
                                  shortcutLabel: searchShortcutLabel,
                                  enabled: hasActiveSession,
                                  disabledReason: activeSessionRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.search),
                                ),
                                commandTile(
                                  key: const Key('shell-top-new-tab'),
                                  actionId: TerminalActionId.newTab,
                                  icon: Icons.add_box_outlined,
                                  title: context.l10n.newTab,
                                  subtitle: context.l10n.newTabDescription,
                                  shortcutLabel: newTabShortcutLabel,
                                  enabled: hasDefaultProfile,
                                  disabledReason: defaultProfileRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.newTab),
                                ),
                              ]),
                              ...visibleGroup(context.l10n.appActions, [
                                commandTile(
                                  key: const Key('shell-command-defaults'),
                                  actionId: TerminalActionId.defaults,
                                  icon: Icons.tune_rounded,
                                  title: context.l10n.defaultsAppearance,
                                  subtitle: context
                                      .l10n
                                      .defaultsAppearanceDescription,
                                  enabled: true,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.defaults),
                                ),
                                commandTile(
                                  key: const Key('shell-reopen-closed-tab'),
                                  actionId: TerminalActionId.reopenClosedTab,
                                  icon: Icons.restore_rounded,
                                  title: context.l10n.reopenClosedTab,
                                  subtitle:
                                      context.l10n.reopenClosedTabDescription,
                                  enabled: canReopenClosedTab,
                                  disabledReason: closedTabRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.reopenClosedTab),
                                ),

                                commandTile(
                                  key: const Key('shell-command-profiles'),
                                  actionId: TerminalActionId.profiles,
                                  icon: Icons.folder_open_rounded,
                                  title: context.l10n.profilesEllipsis,
                                  subtitle: context.l10n.profilesDescription,
                                  enabled: true,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.profiles),
                                ),
                              ]),
                              ...visibleGroup(context.l10n.sessionActions, [
                                if (!hasActiveSession)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      0,
                                      12,
                                      4,
                                    ),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        context.l10n.requiresActiveShellSession,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: palette.textSubtle,
                                            ),
                                      ),
                                    ),
                                  ),
                                commandTile(
                                  key: const Key('shell-toggle-read-only'),
                                  actionId: TerminalActionId.toggleReadOnly,
                                  icon: Icons.lock_outline_rounded,
                                  title: widget.isActiveSessionExited
                                      ? context
                                            .l10n
                                            .mobileSessionDisconnectedTitle
                                      : context.l10n.readOnlyMode(
                                          isActiveSessionReadOnly.toString(),
                                        ),
                                  subtitle: widget.isActiveSessionExited
                                      ? context
                                            .l10n
                                            .mobileSessionDisconnectedDetail
                                      : context.l10n.readOnlyModeDescription,
                                  enabled:
                                      hasActiveSession &&
                                      !widget.isActiveSessionExited,
                                  disabledReason: widget.isActiveSessionExited
                                      ? context
                                            .l10n
                                            .mobileSessionDisconnectedDetail
                                      : activeSessionRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.toggleReadOnly),
                                ),
                                commandTile(
                                  key: const Key('shell-clear-buffer'),
                                  actionId: TerminalActionId.clearBuffer,
                                  icon: Icons.clear_all_rounded,
                                  title: context.l10n.clearBuffer,
                                  subtitle: context.l10n.clearBufferDescription,
                                  shortcutLabel: clearBufferShortcutLabel,
                                  enabled: hasActiveSession,
                                  disabledReason: activeSessionRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.clearBuffer),
                                ),
                                commandTile(
                                  key: const Key('shell-open-sftp-panel'),
                                  actionId: TerminalActionId.openSftpPanel,
                                  icon: Icons.folder_open_rounded,
                                  title: context.l10n.openSftpPanel,
                                  subtitle:
                                      context.l10n.openSftpPanelDescription,
                                  enabled: isActiveSessionSsh,
                                  disabledReason:
                                      context.l10n.requiresActiveSshSession,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.openSftpPanel),
                                ),
                                commandTile(
                                  key: const Key('shell-export-scrollback'),
                                  actionId: TerminalActionId.exportScrollback,
                                  icon: Icons.ios_share_rounded,
                                  title: context.l10n.exportTerminalHistory,
                                  subtitle: context
                                      .l10n
                                      .exportTerminalHistoryDescription,
                                  enabled: hasActiveSession,
                                  disabledReason: activeSessionRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.exportScrollback),
                                ),
                                commandTile(
                                  key: const Key('shell-capabilities'),
                                  actionId:
                                      TerminalActionId.showShellCapabilities,
                                  icon: Icons.fact_check_outlined,
                                  title: context.l10n.shellCapabilities,
                                  subtitle: context
                                      .l10n
                                      .shellCapabilitiesMenuDescription,
                                  enabled: hasActiveSession,
                                  disabledReason: activeSessionRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.showShellCapabilities),
                                ),
                                commandTile(
                                  key: const Key('shell-export-diagnostics'),
                                  actionId: TerminalActionId.exportDiagnostics,
                                  icon: Icons.bug_report_rounded,
                                  title: context.l10n.exportDiagnostics,
                                  subtitle:
                                      context.l10n.exportDiagnosticsDescription,
                                  enabled: hasActiveSession,
                                  disabledReason: activeSessionRequired,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.exportDiagnostics),
                                ),
                              ]),
                              ...visibleGroup(context.l10n.replay, [
                                commandTile(
                                  key: const Key(
                                    'shell-toggle-session-recording',
                                  ),
                                  actionId:
                                      TerminalActionId.toggleSessionRecording,
                                  icon: isActiveSessionRecording
                                      ? Icons.stop_circle_outlined
                                      : isActiveRecordingPendingSave
                                      ? Icons.save_outlined
                                      : Icons.fiber_manual_record_outlined,
                                  title: isActiveSessionRecording
                                      ? context.l10n.stopAndSaveRecording
                                      : isActiveRecordingPendingSave
                                      ? context.l10n.retrySavingRecording
                                      : context.l10n.startRecordingForReplay,
                                  subtitle: context.l10n.recordingDescription,
                                  subtitleMaxLines: 2,
                                  enabled:
                                      hasActiveSession &&
                                      !isActiveRecordingBusy,
                                  disabledReason: hasActiveSession
                                      ? context
                                            .l10n
                                            .recordingOperationInProgress
                                      : activeSessionRequired,
                                  onTap: () => Navigator.of(context).pop(
                                    TerminalActionId.toggleSessionRecording,
                                  ),
                                ),
                                commandTile(
                                  key: const Key('shell-open-recording'),
                                  actionId: TerminalActionId.openRecording,
                                  icon: Icons.video_file_outlined,
                                  title: context.l10n.replayHubTitle,
                                  subtitle: context.l10n.replayHubDescription,
                                  enabled: true,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pop(TerminalActionId.openRecording),
                                ),
                              ]),
                              if (commandTileTraversalOrder == 1.0)
                                Padding(
                                  key: const Key('shell-command-no-results'),
                                  padding: EdgeInsets.all(palette.spacing.lg),
                                  child: Text(
                                    context.l10n.noActionMatches(_query),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: palette.textMuted),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
                      child: Row(
                        children: [
                          Tooltip(
                            message: context.l10n.openCommandPaletteWith(
                              widget.launcherShortcutLabel,
                            ),
                            child: Text(
                              context.l10n.commandPalette,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'zh'
                                  ? '↑↓ 选择　·　Return 执行　·　Esc 关闭'
                                  : '↑↓ Select　·　Return Run　·　Esc Close',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: palette.textSubtle),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: menu,
    );
  }
}

const _commandMenuActionSearchEntries = <MapEntry<String, TerminalActionId>>[
  MapEntry(
    'shell hook capabilities activation status integration 能力 激活 状态',
    TerminalActionId.showShellCapabilities,
  ),
  MapEntry(
    'new tab open current profile terminal shell',
    TerminalActionId.newTab,
  ),
  MapEntry(
    'open recording in replay saved trailrec file',
    TerminalActionId.openRecording,
  ),
  MapEntry(
    'defaults appearance default profile theme',
    TerminalActionId.defaults,
  ),
  MapEntry('reopen closed tab restore tab', TerminalActionId.reopenClosedTab),

  MapEntry(
    'export terminal history scrollback save output text',
    TerminalActionId.exportScrollback,
  ),
  MapEntry(
    'export diagnostics resource cpu memory evidence bundle',
    TerminalActionId.exportDiagnostics,
  ),

  MapEntry('profiles edit shell profiles', TerminalActionId.profiles),
  MapEntry(
    'read only readonly lock block input',
    TerminalActionId.toggleReadOnly,
  ),
  MapEntry(
    'record recording capture replay pty output redact input save',
    TerminalActionId.toggleSessionRecording,
  ),
  MapEntry(
    'clear buffer terminal history screen output command k',
    TerminalActionId.clearBuffer,
  ),

  MapEntry(
    'open sftp panel remote files ssh side sheet file browser',
    TerminalActionId.openSftpPanel,
  ),
  MapEntry(
    'replay recent activity instant terminal frames',
    TerminalActionId.instantReplay,
  ),
  MapEntry('search scrollback find local output', TerminalActionId.search),
];

bool _commandMenuActionMatchesQuery(
  TerminalActionId actionId,
  String query, {
  required String title,
  required String subtitle,
}) {
  final normalized = _normalizeCommandMenuQuery(query);
  if (normalized.isEmpty) {
    return true;
  }

  final fallback = _normalizeCommandMenuQuery(
    '$title $subtitle ${actionId.name}',
  );
  if (_commandMenuQueryMatches(fallback, normalized)) {
    return true;
  }

  return _commandMenuActionSearchEntries
      .where((entry) => entry.value == actionId)
      .map((entry) => entry.key)
      .any((entry) => _commandMenuQueryMatches(entry, normalized));
}

bool _commandMenuQueryMatches(String candidate, String query) {
  final normalizedCandidate = _normalizeCommandMenuQuery(candidate);
  final normalizedQuery = _normalizeCommandMenuQuery(query);
  if (normalizedQuery.isEmpty) {
    return true;
  }
  if (normalizedCandidate.isEmpty) {
    return false;
  }
  if (normalizedCandidate.contains(normalizedQuery)) {
    return true;
  }

  final candidateTokens = normalizedCandidate.split(' ');
  return normalizedQuery
      .split(' ')
      .every(
        (queryToken) => candidateTokens.any(
          (candidateToken) => candidateToken.contains(queryToken),
        ),
      );
}

String _normalizeCommandMenuQuery(String value) {
  return value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

class _PaneDividerHandle extends StatefulWidget {
  const _PaneDividerHandle({
    super.key,
    required this.direction,
    required this.thickness,
    required this.terminalBackground,
    required this.palette,
    required this.onDragUpdate,
    this.focusNode,
    this.ratio,
    this.increasedRatio,
    this.decreasedRatio,
  }) : assert(
         (ratio == null && increasedRatio == null && decreasedRatio == null) ||
             (ratio != null &&
                 increasedRatio != null &&
                 decreasedRatio != null),
         'Provide the current, increased and decreased ratios together.',
       );

  static const keyboardStep = 10.0;

  final Axis direction;
  final double thickness;
  final Color terminalBackground;
  final AppThemeTokens palette;
  final ValueChanged<double> onDragUpdate;
  final FocusNode? focusNode;
  final double? ratio;
  final double? increasedRatio;
  final double? decreasedRatio;

  @override
  State<_PaneDividerHandle> createState() => _PaneDividerHandleState();
}

class _PaneDividerHandleState extends State<_PaneDividerHandle> {
  bool _hovered = false;
  bool _dragging = false;
  bool _focused = false;

  bool get _active => _hovered || _dragging || _focused;

  bool get _canIncrease =>
      widget.ratio == null || widget.increasedRatio! - widget.ratio! >= 0.0001;

  bool get _canDecrease =>
      widget.ratio == null || widget.ratio! - widget.decreasedRatio! >= 0.0001;

  void _adjust(double delta) {
    if (delta > 0 ? _canIncrease : _canDecrease) {
      widget.onDragUpdate(delta);
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final horizontal = widget.direction == Axis.horizontal;
    final increase = horizontal
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowDown;
    final decrease = horizontal
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowUp;
    if (event.logicalKey == increase || event.logicalKey == decrease) {
      _adjust(
        event.logicalKey == increase
            ? _PaneDividerHandle.keyboardStep
            : -_PaneDividerHandle.keyboardStep,
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _setHovered(bool value) {
    if (_hovered == value) {
      return;
    }
    setState(() {
      _hovered = value;
    });
  }

  void _setDragging(bool value) {
    if (_dragging == value) {
      return;
    }
    setState(() {
      _dragging = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.direction == Axis.horizontal;
    final resizeLabel = horizontal
        ? context.l10n.dragResizePanesHorizontally
        : context.l10n.dragResizePanesVertically;
    final chinese = context.l10n.localeName.startsWith('zh');
    final keyboardHint = chinese
        ? (horizontal ? '使用左右方向键调整宽度。' : '使用上下方向键调整高度。')
        : (horizontal
              ? 'Use the left and right arrow keys to adjust width.'
              : 'Use the up and down arrow keys to adjust height.');
    final boundaryHint = !_canIncrease && !_canDecrease
        ? (chinese
              ? '当前空间不足，无法调整窗格大小。'
              : 'The available space does not allow resizing panes.')
        : [
            if (!_canDecrease) chinese ? '已达到最小尺寸。' : 'Minimum size reached.',
            if (!_canIncrease) chinese ? '已达到最大尺寸。' : 'Maximum size reached.',
          ].join(' ');
    String? ratioLabel(double? ratio) {
      if (ratio == null) return null;
      final side = chinese
          ? (horizontal ? '左侧窗格' : '上方窗格')
          : (horizontal ? 'Left panes' : 'Top panes');
      return '$side: ${(ratio * 100).toStringAsFixed(1)}%';
    }

    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 90);
    final background = _active
        ? widget.palette.accent.withValues(alpha: _dragging ? 0.16 : 0.09)
        : widget.terminalBackground;
    final lineColor = _focused
        ? widget.palette.focusRing
        : _active
        ? widget.palette.accent.withValues(alpha: _dragging ? 0.86 : 0.68)
        : widget.palette.borderStrong.withValues(alpha: 0.72);
    final lineThickness = _active ? 2.0 : 1.0;

    return SizedBox(
      width: horizontal ? widget.thickness : double.infinity,
      height: horizontal ? double.infinity : widget.thickness,
      child: Focus(
        focusNode: widget.focusNode,
        includeSemantics: false,
        onFocusChange: (focused) => setState(() => _focused = focused),
        onKeyEvent: _handleKey,
        child: MouseRegion(
          cursor: horizontal
              ? SystemMouseCursors.resizeLeftRight
              : SystemMouseCursors.resizeUpDown,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: Tooltip(
            message: [
              resizeLabel,
              keyboardHint,
              if (boundaryHint.isNotEmpty) boundaryHint,
            ].join('\n'),
            excludeFromSemantics: true,
            child: Semantics(
              key: Key('shell-pane-divider-semantics-${widget.direction.name}'),
              label: context.l10n.terminalActionName('resize_pane'),
              hint: [
                keyboardHint,
                if (boundaryHint.isNotEmpty) boundaryHint,
              ].join(' '),
              focusable: true,
              focused: _focused,
              slider: true,
              value: ratioLabel(widget.ratio),
              increasedValue: _canIncrease
                  ? ratioLabel(widget.increasedRatio)
                  : null,
              decreasedValue: _canDecrease
                  ? ratioLabel(widget.decreasedRatio)
                  : null,
              onIncrease: _canIncrease
                  ? () => _adjust(_PaneDividerHandle.keyboardStep)
                  : null,
              onDecrease: _canDecrease
                  ? () => _adjust(-_PaneDividerHandle.keyboardStep)
                  : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragStart: horizontal
                    ? (_) => _setDragging(true)
                    : null,
                onHorizontalDragEnd: horizontal
                    ? (_) => _setDragging(false)
                    : null,
                onHorizontalDragCancel: horizontal
                    ? () => _setDragging(false)
                    : null,
                onHorizontalDragUpdate: horizontal
                    ? (details) => widget.onDragUpdate(details.delta.dx)
                    : null,
                onVerticalDragStart: horizontal
                    ? null
                    : (_) => _setDragging(true),
                onVerticalDragEnd: horizontal
                    ? null
                    : (_) => _setDragging(false),
                onVerticalDragCancel: horizontal
                    ? null
                    : () => _setDragging(false),
                onVerticalDragUpdate: horizontal
                    ? null
                    : (details) => widget.onDragUpdate(details.delta.dy),
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  color: background,
                  child: Align(
                    alignment: Alignment.center,
                    child: AnimatedContainer(
                      key: Key(
                        'shell-pane-divider-line-${widget.direction.name}',
                      ),
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      width: horizontal ? lineThickness : double.infinity,
                      height: horizontal ? double.infinity : lineThickness,
                      decoration: BoxDecoration(
                        color: lineColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellCommandTile extends StatelessWidget {
  const _ShellCommandTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    this.selected = false,
    this.disabledReason,
    this.subtitleMaxLines = 1,
    this.shortcutLabel,
    this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final String? disabledReason;
  final int subtitleMaxLines;
  final String? shortcutLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final effectiveSubtitle = enabled
        ? subtitle
        : context.l10n.unavailableReason(
            disabledReason ?? context.l10n.unavailableInCurrentContext,
          );
    return ListTile(
      selected: selected,
      selectedTileColor: palette.selected,
      dense: true,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -1),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      minTileHeight: 48,
      minVerticalPadding: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.radius.lg),
      ),
      hoverColor: _shellTileHoverColor(palette),
      focusColor: _shellTileFocusColor(palette),
      minLeadingWidth: 26,
      horizontalTitleGap: 8,
      leading: Icon(
        icon,
        size: 18,
        color: enabled
            ? (selected ? palette.textPrimary : palette.accent)
            : palette.textSubtle,
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: enabled ? palette.textPrimary : palette.textSubtle,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        effectiveSubtitle,
        maxLines: enabled ? subtitleMaxLines : 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: palette.textSubtle),
      ),
      trailing: shortcutLabel == null
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: palette.chrome,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: palette.borderStrong, width: .5),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  shortcutLabel!,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: enabled ? palette.textMuted : palette.textSubtle,
                  ),
                ),
              ),
            ),
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }
}

Color _shellTileHoverColor(AppThemeTokens palette) {
  return palette.selected.withValues(alpha: 0.44);
}

Color _shellTileFocusColor(AppThemeTokens palette) {
  return palette.selected.withValues(alpha: 0.56);
}
