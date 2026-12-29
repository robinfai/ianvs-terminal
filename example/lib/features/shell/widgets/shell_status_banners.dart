import 'dart:async';

import 'package:flutter/material.dart';

import '../../../ui/app_ui.dart';
import '../../profiles/profile_models.dart';
import 'shell_action_buttons.dart';

class ShellConfigurationWarningsBanner extends StatelessWidget {
  const ShellConfigurationWarningsBanner({
    super.key,
    required this.palette,
    required this.warnings,
    required this.onReviewProfiles,
    required this.onDismiss,
  });

  final AppThemeTokens palette;
  final List<TerminalProfileLoadWarning> warnings;
  final Future<void> Function() onReviewProfiles;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('shell-configuration-warnings'),
      decoration: BoxDecoration(
        color: palette.warningContainer,
        border: Border(bottom: BorderSide(color: palette.warning)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: palette.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.configurationWarningsSummary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final warning in warnings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            terminalProfileLoadWarningMessage(warning),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: palette.textSubtle),
                          ),
                        ),
                    ],
                  ),
                ),
                buildCompactActionButton(
                  key: const Key('shell-configuration-warnings-dismiss'),
                  tooltip: context.l10n.dismissConfigurationWarnings,
                  onPressed: onDismiss,
                  icon: Icon(Icons.close_rounded, color: palette.textSubtle),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                FilledButton.tonal(
                  key: const Key('shell-configuration-warnings-review'),
                  onPressed: () => unawaited(onReviewProfiles()),
                  child: Text(context.l10n.reviewProfiles),
                ),
                const SizedBox(width: 6),
                TextButton(
                  onPressed: onDismiss,
                  child: Text(context.l10n.dismiss),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ShellRuntimeErrorBanner extends StatelessWidget {
  const ShellRuntimeErrorBanner({
    super.key,
    required this.palette,
    required this.message,
    required this.onDismiss,
    this.onUseCurrentLayout,
    this.summary,
  });

  final AppThemeTokens palette;
  final String message;
  final String? summary;
  final VoidCallback onDismiss;
  final VoidCallback? onUseCurrentLayout;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: context.l10n.terminalRuntimeError,
      child: DecoratedBox(
        key: const Key('shell-runtime-error'),
        decoration: BoxDecoration(
          color: palette.dangerContainer,
          border: Border(bottom: BorderSide(color: palette.danger)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, color: palette.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  onUseCurrentLayout != null
                      ? context.l10n.layoutRestoreIncomplete
                      : summary ?? context.l10n.mobileOperationFailed,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: palette.textPrimary),
                ),
              ),
              if (onUseCurrentLayout != null)
                TextButton(
                  onPressed: onUseCurrentLayout,
                  child: Text(context.l10n.useCurrentLayout),
                ),
              AppActionButton(
                buttonKey: const Key('shell-runtime-error-details'),
                tone: AppActionTone.ghost,
                tooltip: context.l10n.mobileErrorDetails,
                label: context.usesMobileNavigation
                    ? null
                    : context.l10n.mobileErrorDetails,
                icon: Icons.info_outline_rounded,
                onPressed: () => showDialog<void>(
                  context: context,
                  animationStyle: appDialogAnimation(context),
                  builder: (context) => AlertDialog(
                    title: Text(context.l10n.terminalRuntimeError),
                    content: SingleChildScrollView(
                      child: SelectableText(message),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(context.l10n.closeDialog),
                      ),
                    ],
                  ),
                ),
              ),
              buildCompactActionButton(
                key: const Key('shell-runtime-error-dismiss'),
                tooltip: context.l10n.dismissRuntimeError,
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

class ShellZmodemRecoveryBanner extends StatelessWidget {
  const ShellZmodemRecoveryBanner({
    super.key,
    required this.palette,
    required this.filename,
    required this.sourceLabel,
    required this.onReveal,
    required this.onDiscard,
  });

  final AppThemeTokens palette;
  final String filename;
  final String sourceLabel;
  final VoidCallback onReveal;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.zmodemPreservedSemantics(filename, sourceLabel),
      child: DecoratedBox(
        key: const Key('shell-zmodem-recovery'),
        decoration: BoxDecoration(
          color: palette.warningContainer,
          border: Border(bottom: BorderSide(color: palette.warning)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: palette.warning),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  l10n.zmodemPublishFailedPreserved(filename, sourceLabel),
                  key: const Key('shell-zmodem-recovery-message'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: palette.textPrimary),
                ),
              ),
              TextButton(
                key: const Key('shell-zmodem-recovery-reveal'),
                onPressed: onReveal,
                child: Text(l10n.reveal),
              ),
              Tooltip(
                message: l10n.permanentlyDeletePreservedZmodem,
                child: Semantics(
                  button: true,
                  label: l10n.permanentlyDeletePreservedZmodem,
                  child: TextButton(
                    key: const Key('shell-zmodem-recovery-dismiss'),
                    onPressed: onDiscard,
                    child: Text(l10n.discardFileEllipsis),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ShellZmodemTransferBanner extends StatelessWidget {
  const ShellZmodemTransferBanner({
    super.key,
    required this.palette,
    required this.transferId,
    required this.title,
    required this.detail,
    required this.progress,
    required this.receiving,
    required this.cancelling,
    required this.announcePhase,
    required this.onCancel,
    this.onRetry,
  });

  final AppThemeTokens palette;
  final String transferId;
  final String title;
  final String detail;
  final double? progress;
  final bool receiving;
  final bool cancelling;
  final bool announcePhase;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      container: true,
      child: DecoratedBox(
        key: Key('shell-zmodem-transfer-$transferId'),
        decoration: BoxDecoration(
          color: palette.selected,
          border: Border(bottom: BorderSide(color: palette.accent)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(
            children: [
              if (announcePhase)
                Semantics(
                  liveRegion: true,
                  label: '$title. $detail',
                  child: const SizedBox.shrink(),
                ),
              Icon(
                receiving ? Icons.download_rounded : Icons.upload_rounded,
                color: palette.accent,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      key: const Key('shell-zmodem-transfer-detail'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      container: true,
                      label: l10n.zmodemProgress,
                      value: progress == null
                          ? l10n.indeterminate
                          : l10n.percentValue((progress! * 100).floor()),
                      liveRegion: false,
                      child: ExcludeSemantics(
                        child: LinearProgressIndicator(
                          key: const Key('shell-zmodem-transfer-progress'),
                          value: progress,
                          minHeight: 3,
                          color: palette.accent,
                          backgroundColor: palette.border,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (onRetry != null) ...[
                TextButton.icon(
                  key: const Key('shell-zmodem-transfer-retry'),
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(l10n.retry),
                ),
                const SizedBox(width: 4),
              ],
              TextButton.icon(
                key: const Key('shell-zmodem-transfer-cancel'),
                onPressed: onCancel,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(cancelling ? l10n.cancelling : l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
