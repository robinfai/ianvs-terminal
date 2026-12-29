import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/app_ui.dart';
import '../../preferences/app_preferences_models.dart';
import '../../sessions/session_controller.dart';
import '../../terminal_composer/terminal_mode.dart';
import '../../terminal_composer/terminal_mode_indicator.dart';
import '../mobile_shell_menu_actions.dart';
import '../shell_action_registry.dart';

class MobileShellHeader extends StatelessWidget {
  const MobileShellHeader({
    super.key,
    required this.title,
    required this.onReplay,
    required this.onSettings,
    this.onBack,
    this.onSessions,
    this.onFiles,
    this.onMore,
    this.mode,
    this.aiAction,
  });
  final String title;
  final VoidCallback onReplay;
  final VoidCallback onSettings;
  final VoidCallback? onBack;
  final VoidCallback? onSessions;
  final VoidCallback? onFiles;
  final VoidCallback? onMore;
  final TerminalModeState? mode;
  final Widget? aiAction;

  @override
  Widget build(BuildContext context) => AppMobileHeader(
    title: title,
    leading: onBack == null
        ? null
        : IconButton(
            key: const Key('mobile-connections-back'),
            tooltip: context.l10n.mobileConnections,
            onPressed: onBack,
            icon: const Icon(Icons.chevron_left),
          ),
    titleWidget: onSessions == null
        ? null
        : TextButton(
            key: const Key('mobile-session-picker'),
            onPressed: onSessions,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.expand_more_rounded),
              ],
            ),
          ),
    actions: [
      if (onBack == null) ...[
        IconButton(
          key: const Key('shell-open-recording'),
          tooltip: context.l10n.mobileReplay,
          onPressed: onReplay,
          icon: const Icon(Icons.play_circle_outline_rounded),
        ),
        IconButton(
          key: const Key('shell-command-defaults'),
          tooltip: context.l10n.mobileSettings,
          onPressed: onSettings,
          icon: const Icon(Icons.settings_outlined),
        ),
      ] else ...[
        ?aiAction,
        if (onFiles != null)
          IconButton(
            key: const Key('shell-open-sftp-panel'),
            tooltip: context.l10n.mobileFiles,
            onPressed: onFiles,
            icon: const Icon(Icons.folder_outlined),
          ),
        Semantics(
          liveRegion: mode?.notice != null,
          label: mode == null ? null : _mobileModeNotice(context, mode!),
          child: IconButton(
            key: const Key('shell-chrome-menu'),
            tooltip: context.l10n.mobileSessionActions,
            onPressed: onMore,
            icon: Badge(
              key: const Key('mobile-terminal-mode-notice'),
              isLabelVisible: mode?.notice != null,
              backgroundColor: context.appTheme.accent,
              child: const Icon(Icons.more_horiz_rounded),
            ),
          ),
        ),
      ],
    ],
  );
}

class MobileTerminalToolbar extends StatelessWidget {
  const MobileTerminalToolbar({
    super.key,
    required this.onKeyboard,
    required this.onSearch,
    required this.onReplay,
    required this.onRecording,
    required this.recording,
    required this.pendingSave,
  });
  final VoidCallback? onKeyboard;
  final VoidCallback onSearch;
  final VoidCallback onReplay;
  final VoidCallback? onRecording;
  final bool recording;
  final bool pendingSave;

  @override
  Widget build(BuildContext context) {
    Widget action(
      String key,
      IconData icon,
      String label,
      VoidCallback? onTap, {
      bool active = false,
    }) => Expanded(
      child: TextButton(
        key: Key(key),
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: active
              ? Theme.of(context).colorScheme.error
              : context.appTheme.textMuted,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 12,
                color: active
                    ? Theme.of(context).colorScheme.error
                    : context.appTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
    return Material(
      color: context.appTheme.canvas,
      child: Row(
        children: [
          action(
            'mobile-show-keyboard',
            Icons.keyboard_outlined,
            context.l10n.mobileKeyboard,
            onKeyboard,
          ),
          action(
            'shell-search-scrollback-top',
            Icons.search_rounded,
            context.l10n.search,
            onSearch,
          ),
          action(
            'shell-toggle-session-recording',
            recording
                ? Icons.stop_circle_outlined
                : pendingSave
                ? Icons.save_outlined
                : Icons.fiber_manual_record_outlined,
            recording
                ? context.l10n.mobileStopRecording
                : pendingSave
                ? context.l10n.retrySavingRecording
                : context.l10n.mobileRecord,
            onRecording,
            active: recording,
          ),
          action(
            'shell-open-recording',
            Icons.play_circle_outline_rounded,
            context.l10n.mobileReplay,
            onReplay,
          ),
        ],
      ),
    );
  }
}

String _mobileModeNotice(BuildContext context, TerminalModeState mode) =>
    terminalModeNoticeMessage(context.l10n, mode, mobile: true);

class MobileTerminalModes extends ConsumerWidget {
  const MobileTerminalModes({
    super.key,
    required this.sessionId,
    this.hasUnifiedWorkspace,
  });
  final String sessionId;
  final bool Function()? hasUnifiedWorkspace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(
      sessionControllerProvider.select(
        (state) => state.tabs
            .expand((tab) => tab.effectivePanes)
            .where((pane) => pane.sessionId == sessionId)
            .firstOrNull
            ?.terminalMode,
      ),
    );
    if (mode == null) return const SizedBox.shrink();
    final unified = hasUnifiedWorkspace?.call() ?? false;
    final selectedMode = unified ? TerminalViewMode.blocks : mode.mode;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mode.notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                unified && mode.unavailableReason != null
                    ? blockUnavailableMessage(
                        context.l10n,
                        mode.unavailableReason,
                      )
                    : _mobileModeNotice(context, mode),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        for (final value in TerminalViewMode.values)
          ListTile(
            key: Key('terminal-mode-${value.name}-$sessionId'),
            leading: Icon(
              value == TerminalViewMode.blocks
                  ? Icons.view_agenda_outlined
                  : Icons.terminal_rounded,
            ),
            title: Text(
              value == TerminalViewMode.blocks
                  ? 'Block + AI'
                  : context.l10n.terminalModeNormal,
            ),
            subtitle: value == TerminalViewMode.blocks && !mode.canUseBlocks
                ? Text(
                    blockUnavailableMessage(
                      context.l10n,
                      mode.unavailableReason,
                    ),
                  )
                : null,
            selected: selectedMode == value,
            trailing: selectedMode == value
                ? const Icon(Icons.check_rounded)
                : null,
            enabled: value == TerminalViewMode.normal || mode.canUseBlocks,
            onTap: () => Navigator.pop(context, value),
          ),
        ListTile(
          key: Key('terminal-mode-recheck-$sessionId'),
          leading: const Icon(Icons.refresh_rounded),
          title: Text(context.l10n.terminalModeRecheck),
          enabled:
              mode.unavailableReason != BlockUnavailableReason.exited &&
              mode.unavailableReason != BlockUnavailableReason.readOnly,
          onTap: () => Navigator.pop(context, TerminalModeMenuAction.recheck),
        ),
        const Divider(),
      ],
    );
  }
}

class MobileSessionMenu extends ConsumerWidget {
  const MobileSessionMenu({
    super.key,
    required this.sessionId,
    required this.readOnly,
    required this.canReopen,
    this.hasUnifiedWorkspace,
  });
  final String? sessionId;
  final bool readOnly;
  final bool canReopen;
  final bool Function()? hasUnifiedWorkspace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pane = ref.watch(
      sessionControllerProvider.select(
        (state) => state.tabs
            .expand((tab) => tab.effectivePanes)
            .where((pane) => pane.sessionId == sessionId)
            .firstOrNull,
      ),
    );
    final hasSession = pane != null;
    Widget action(
      String key,
      TerminalActionId action,
      IconData icon,
      String title, {
      bool destructive = false,
    }) => ListTile(
      key: Key(key),
      leading: Icon(icon),
      title: Text(title),
      textColor: destructive ? Theme.of(context).colorScheme.error : null,
      iconColor: destructive ? Theme.of(context).colorScheme.error : null,
      onTap: () => Navigator.pop(context, action),
    );
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          key: const Key('mobile-session-menu'),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.mobileSessionActions,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: context.l10n.close,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (hasSession) ...[
              if (pane.isExited && pane.profileSnapshot?.isSsh == true)
                ListTile(
                  key: const Key('mobile-session-menu-reconnect'),
                  leading: const Icon(Icons.refresh_rounded),
                  title: Text(
                    ref
                                .watch(sessionControllerProvider)
                                .liveReconnectionFor(sessionId!) !=
                            null
                        ? context.l10n.mobileSessionOpenCurrent
                        : context.l10n.mobileSessionReconnect,
                  ),
                  onTap: () => Navigator.pop(
                    context,
                    MobileConnectionMenuAction.reconnect,
                  ),
                ),
              ListTile(
                key: const Key('mobile-session-menu-close'),
                leading: Icon(
                  pane.isExited
                      ? Icons.delete_outline_rounded
                      : Icons.link_off_rounded,
                ),
                title: Text(
                  pane.isExited
                      ? context.l10n.mobileSessionRemove
                      : context.l10n.mobileSessionDisconnect,
                ),
                onTap: () =>
                    Navigator.pop(context, MobileConnectionMenuAction.close),
              ),
              const Divider(),
              if (!pane.isExited)
                MobileTerminalModes(
                  sessionId: sessionId!,
                  hasUnifiedWorkspace: hasUnifiedWorkspace,
                ),
              action(
                'shell-capabilities',
                TerminalActionId.showShellCapabilities,
                Icons.fact_check_outlined,
                context.l10n.shellCapabilities,
              ),
              if (!pane.isExited)
                action(
                  'shell-toggle-read-only',
                  TerminalActionId.toggleReadOnly,
                  readOnly
                      ? Icons.lock_open_rounded
                      : Icons.lock_outline_rounded,
                  context.l10n.readOnlyMode(readOnly.toString()),
                ),
              action(
                'shell-export-scrollback',
                TerminalActionId.exportScrollback,
                Icons.copy_rounded,
                context.l10n.mobileCopyHistory,
              ),
            ],
            action(
              'shell-command-profiles',
              TerminalActionId.profiles,
              Icons.dns_outlined,
              context.l10n.mobileManageConnections,
            ),
            action(
              'shell-command-defaults',
              TerminalActionId.defaults,
              Icons.settings_outlined,
              context.l10n.mobileSettings,
            ),
            if ((hasSession && !pane.isExited) || canReopen)
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                key: const Key('mobile-session-advanced'),
                title: Text(context.l10n.mobileAdvanced),
                children: [
                  if (canReopen)
                    action(
                      'shell-reopen-closed-tab',
                      TerminalActionId.reopenClosedTab,
                      Icons.restore_rounded,
                      context.l10n.reopenClosedTab,
                    ),
                  if (hasSession && !pane.isExited) ...[
                    action(
                      'shell-clear-buffer',
                      TerminalActionId.clearBuffer,
                      Icons.clear_all_rounded,
                      context.l10n.clearBuffer,
                      destructive: true,
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
