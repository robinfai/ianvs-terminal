import 'package:flutter/material.dart';

import '../../../ui/app_ui.dart';
import 'shell_action_buttons.dart';

class ShellStartupSurface extends StatelessWidget {
  const ShellStartupSurface({
    super.key,
    required this.palette,
    required this.errorMessage,
    required this.onRetry,
    required this.onOpenSettings,
    this.onRepairSettings,
    this.onUseLocalSnapshot,
    this.remoteFallbackSwitching = false,
  });

  final AppThemeTokens palette;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final VoidCallback onOpenSettings;
  final VoidCallback? onRepairSettings;
  final VoidCallback? onUseLocalSnapshot;
  final bool remoteFallbackSwitching;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.terminalSurface,
        border: Border(top: BorderSide(color: palette.terminalFrame)),
      ),
      child: errorMessage == null
          ? const SizedBox.expand()
          : Semantics(
              container: true,
              liveRegion: true,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppEmptyState(
                    key: const Key('shell-startup-error'),
                    title: context.l10n.terminalCouldNotStart,
                    message: context.l10n.terminalCouldNotStartHelp,
                    supportingText: errorMessage,
                    action: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AppActionButton(
                          buttonKey: const Key('shell-startup-settings'),
                          tone: AppActionTone.secondary,
                          icon: Icons.settings_rounded,
                          label: context.l10n.dataServiceSettings,
                          onPressed: onOpenSettings,
                        ),
                        if (onRepairSettings != null)
                          AppActionButton(
                            buttonKey: const Key(
                              'shell-startup-repair-settings',
                            ),
                            tone: AppActionTone.secondary,
                            icon: Icons.build_circle_outlined,
                            label: context.l10n.repairTerminalSettings,
                            onPressed: onRepairSettings,
                          ),
                        if (onUseLocalSnapshot != null ||
                            remoteFallbackSwitching)
                          AppActionButton(
                            buttonKey: const Key(
                              'shell-startup-use-local-snapshot',
                            ),
                            tone: AppActionTone.secondary,
                            icon: Icons.cloud_off_rounded,
                            label: remoteFallbackSwitching
                                ? context.l10n.switchingToLocalSnapshot
                                : context.l10n.useLastRemoteSnapshot,
                            onPressed: onUseLocalSnapshot,
                          ),
                        AppActionButton(
                          buttonKey: const Key('shell-startup-retry'),
                          icon: Icons.refresh,
                          label: context.l10n.retry,
                          onPressed: onRetry,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class ShellSessionLoadingSurface extends StatelessWidget {
  const ShellSessionLoadingSurface({
    super.key,
    required this.sessionId,
    required this.profileName,
    required this.palette,
  });

  final String sessionId;
  final String profileName;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.loadingTerminalSession(profileName);
    return Semantics(
      identifier: 'shell-session-loading-$sessionId',
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.terminalSurface,
            border: Border(top: BorderSide(color: palette.terminalFrame)),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSubtle,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ShellEmptyState extends StatelessWidget {
  const ShellEmptyState({
    super.key,
    required this.palette,
    required this.title,
    required this.message,
    required this.defaultSummary,
    required this.onNewTab,
  });

  final AppThemeTokens palette;
  final String title;
  final String message;
  final String defaultSummary;
  final VoidCallback? onNewTab;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.terminalSurface,
        border: Border(top: BorderSide(color: palette.terminalFrame)),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppEmptyState(
            title: title,
            message: message,
            supportingText: defaultSummary,
            action: AppActionButton(
              buttonKey: const Key('shell-empty-new-tab'),
              icon: Icons.add_box_outlined,
              label: context.l10n.newTabTitleCase,
              onPressed: onNewTab,
            ),
          ),
        ),
      ),
    );
  }
}

class DataApiStartupWarningBanner extends StatelessWidget {
  const DataApiStartupWarningBanner({
    super.key,
    required this.palette,
    required this.message,
    required this.onDismiss,
  });

  final AppThemeTokens palette;
  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: context.l10n.dataServiceWarning,
      child: DecoratedBox(
        key: const Key('data-api-startup-warning'),
        decoration: BoxDecoration(
          color: palette.warningContainer,
          border: Border(bottom: BorderSide(color: palette.warning)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(
            children: [
              Icon(Icons.sync_problem_rounded, color: palette.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: palette.textPrimary),
                ),
              ),
              buildCompactActionButton(
                key: const Key('data-api-startup-warning-dismiss'),
                tooltip: context.l10n.dismissDataServiceWarning,
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, color: palette.textSubtle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
