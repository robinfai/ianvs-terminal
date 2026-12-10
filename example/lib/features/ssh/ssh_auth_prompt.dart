import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_ui.dart';
import '../terminal/terminal.dart' as terminal;

Future<void> releaseTerminalInputForModal() async {
  FocusManager.instance.primaryFocus?.unfocus();
  try {
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  } on MissingPluginException {
    // Desktop/test hosts may not install a text-input platform channel.
  } on PlatformException {
    // A failed keyboard dismissal must not strand the modal-open gate.
  }
}

typedef SshAuthenticationResponder =
    FutureOr<bool> Function({
      required terminal.TerminalSessionSshAuthPromptEvent event,
      required List<String> responses,
      required bool cancel,
    });

typedef SshHostKeyResponder =
    FutureOr<bool> Function({
      required terminal.TerminalSessionSshHostKeyPromptEvent event,
      required bool accept,
    });

final class SshHostKeyPromptPresenter {
  Future<void> _tail = Future<void>.value();
  final Set<String> _cancelledSessionIds = <String>{};
  final Map<String, int> _pendingBySessionId = <String, int>{};
  ({String sessionId, ValueNotifier<bool> cancellation})? _active;

  void cancelSession(String sessionId) {
    if (!_pendingBySessionId.containsKey(sessionId)) return;
    _cancelledSessionIds.add(sessionId);
    final active = _active;
    if (active?.sessionId == sessionId) {
      active!.cancellation.value = true;
    }
  }

  Future<void> enqueue(
    BuildContext context,
    terminal.TerminalSessionSshHostKeyPromptEvent event,
    SshHostKeyResponder responder,
  ) {
    _pendingBySessionId.update(
      event.sessionId,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    return _tail = _tail
        .catchError((_) {})
        .then((_) async {
          if (!context.mounted ||
              !event.isValid ||
              _cancelledSessionIds.contains(event.sessionId)) {
            return;
          }
          await releaseTerminalInputForModal();
          if (!context.mounted ||
              _cancelledSessionIds.contains(event.sessionId)) {
            return;
          }
          final cancellation = ValueNotifier<bool>(false);
          _active = (sessionId: event.sessionId, cancellation: cancellation);
          final accepted = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (_) => SshHostKeyPromptDialog(
              event: event,
              cancellation: cancellation,
            ),
          );
          if (_active?.cancellation == cancellation) _active = null;
          cancellation.dispose();
          if (_cancelledSessionIds.contains(event.sessionId)) return;
          final responseAccepted = await responder(
            event: event,
            accept: accepted == true,
          );
          if (!responseAccepted && context.mounted) {
            AppNotifications.message(
              context,
              context.l10n.sshHostKeyPromptInactive,
            );
          }
        })
        .catchError((_) {})
        .whenComplete(() {
          final remaining = (_pendingBySessionId[event.sessionId] ?? 1) - 1;
          if (remaining <= 0) {
            _pendingBySessionId.remove(event.sessionId);
            _cancelledSessionIds.remove(event.sessionId);
          } else {
            _pendingBySessionId[event.sessionId] = remaining;
          }
        });
  }

  void present(
    BuildContext context,
    terminal.TerminalSessionSshHostKeyPromptEvent event,
    terminal.TerminalRuntimeController runtime,
  ) {
    unawaited(
      enqueue(context, event, ({required event, required accept}) {
        return runtime.respondSshHostKey(
          event.sessionId,
          challengeId: event.challengeId!,
          accept: accept,
        );
      }),
    );
  }
}

class SshHostKeyPromptDialog extends StatefulWidget {
  const SshHostKeyPromptDialog({
    super.key,
    required this.event,
    this.cancellation,
  });

  final terminal.TerminalSessionSshHostKeyPromptEvent event;
  final ValueNotifier<bool>? cancellation;

  @override
  State<SshHostKeyPromptDialog> createState() => _SshHostKeyPromptDialogState();
}

class _SshHostKeyPromptDialogState extends State<SshHostKeyPromptDialog> {
  @override
  void initState() {
    super.initState();
    widget.cancellation?.addListener(_handleCancellation);
    if (widget.cancellation?.value == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _dismissIfMounted());
    }
  }

  @override
  void dispose() {
    widget.cancellation?.removeListener(_handleCancellation);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final changed =
        event.reason == terminal.TerminalSshHostKeyPromptReason.changed;
    final palette = context.appTheme;
    return AlertDialog(
      key: const Key('ssh-host-key-prompt-dialog'),
      backgroundColor: context.groupedBackground,
      scrollable: true,
      icon: Center(
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: changed ? palette.dangerContainer : palette.selected,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            changed ? Icons.warning_amber_rounded : Icons.shield_outlined,
            color: changed ? palette.danger : palette.accent,
          ),
        ),
      ),
      title: Text(
        changed
            ? context.l10n.sshHostKeyChanged
            : context.l10n.trustThisSshHost,
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              changed
                  ? context.l10n.sshHostKeyChangedWarning
                  : context.l10n.sshUnknownHostWarning,
            ),
            SizedBox(height: palette.spacing.lg),
            AppSettingsSection(
              children: [
                for (final field in [
                  (context.l10n.server, '${event.host}:${event.port}', false),
                  (context.l10n.algorithm, event.algorithm!, false),
                  (context.l10n.sha256Fingerprint, event.fingerprint!, true),
                ])
                  Builder(
                    builder: (context) {
                      final label = Text(
                        field.$1,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: palette.textMuted),
                      );
                      final value = SelectableText(
                        field.$2,
                        key: field.$3
                            ? const Key('ssh-host-key-fingerprint')
                            : null,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      );
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child:
                            MediaQuery.sizeOf(context).width >= 520 &&
                                !context.usesAppleGroups &&
                                MediaQuery.textScalerOf(context).scale(13) <=
                                    19.5
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(width: 116, child: label),
                                  Expanded(child: value),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  label,
                                  const SizedBox(height: 3),
                                  value,
                                ],
                              ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 36)),
          autofocus: true,
          key: const Key('ssh-host-key-reject'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.reject),
        ),
        OutlinedButton(
          key: const Key('ssh-host-key-accept'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(80, 36),
            foregroundColor: changed ? palette.danger : palette.accent,
            backgroundColor: changed ? palette.dangerContainer : null,
            side: BorderSide(color: changed ? palette.danger : palette.border),
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            changed
                ? context.l10n.replaceKeyAndContinue
                : context.l10n.trustAndContinue,
          ),
        ),
      ],
    );
  }

  void _handleCancellation() {
    if (widget.cancellation?.value == true) _dismissIfMounted();
  }

  void _dismissIfMounted() {
    if (mounted) Navigator.of(context).pop();
  }
}

/// Serializes keyboard-interactive rounds so a server can issue a password,
/// OTP, approval, or any later challenge without overlapping modal dialogs.
final class SshAuthenticationPromptPresenter {
  Future<void> _tail = Future<void>.value();
  final Set<String> _cancelledSessionIds = <String>{};
  final Map<String, int> _pendingBySessionId = <String, int>{};
  ({String sessionId, ValueNotifier<bool> cancellation})? _active;

  void cancelSession(String sessionId) {
    if (!_pendingBySessionId.containsKey(sessionId)) {
      return;
    }
    _cancelledSessionIds.add(sessionId);
    final active = _active;
    if (active?.sessionId == sessionId) {
      active!.cancellation.value = true;
    }
  }

  Future<void> enqueue(
    BuildContext context,
    terminal.TerminalSessionSshAuthPromptEvent event,
    SshAuthenticationResponder responder,
  ) {
    _pendingBySessionId.update(
      event.sessionId,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    // Keep later server rounds usable even if a previous dialog was disposed
    // or its responder failed while the session was closing.
    return _tail = _tail
        .catchError((_) {})
        .then((_) async {
          if (!context.mounted ||
              !event.isValid ||
              _cancelledSessionIds.contains(event.sessionId)) {
            return;
          }
          await releaseTerminalInputForModal();
          if (!context.mounted ||
              _cancelledSessionIds.contains(event.sessionId)) {
            return;
          }
          final cancellation = ValueNotifier<bool>(false);
          _active = (sessionId: event.sessionId, cancellation: cancellation);
          final responses = await showDialog<List<String>>(
            context: context,
            barrierDismissible: false,
            builder: (_) => SshAuthenticationPromptDialog(
              event: event,
              cancellation: cancellation,
            ),
          );
          if (_active?.cancellation == cancellation) {
            _active = null;
          }
          cancellation.dispose();
          if (_cancelledSessionIds.contains(event.sessionId)) {
            return;
          }
          final accepted = await responder(
            event: event,
            responses: responses ?? const <String>[],
            cancel: responses == null,
          );
          if (!accepted && context.mounted) {
            AppNotifications.message(
              context,
              context.l10n.sshAuthenticationPromptInactive,
            );
          }
        })
        .catchError((_) {})
        .whenComplete(() {
          final remaining = (_pendingBySessionId[event.sessionId] ?? 1) - 1;
          if (remaining <= 0) {
            _pendingBySessionId.remove(event.sessionId);
            _cancelledSessionIds.remove(event.sessionId);
          } else {
            _pendingBySessionId[event.sessionId] = remaining;
          }
        });
  }
}

class SshAuthenticationPromptDialog extends StatefulWidget {
  const SshAuthenticationPromptDialog({
    super.key,
    required this.event,
    this.cancellation,
  });

  final terminal.TerminalSessionSshAuthPromptEvent event;
  final ValueNotifier<bool>? cancellation;

  @override
  State<SshAuthenticationPromptDialog> createState() =>
      _SshAuthenticationPromptDialogState();
}

class _SshAuthenticationPromptDialogState
    extends State<SshAuthenticationPromptDialog> {
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.event.prompts.length,
      (_) => TextEditingController(),
    );
    widget.cancellation?.addListener(_handleCancellation);
    if (widget.cancellation?.value == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _dismissIfMounted());
    }
  }

  @override
  void dispose() {
    widget.cancellation?.removeListener(_handleCancellation);
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final palette = context.appTheme;
    final challengeName = event.name.trim().isEmpty
        ? context.l10n.sshAuthentication
        : event.name.trim();
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final horizontalInset = viewportWidth < 600 ? 16.0 : 40.0;
    final contentWidth = (viewportWidth - horizontalInset * 2 - 48).clamp(
      0.0,
      420.0,
    );
    return AlertDialog(
      key: const Key('ssh-auth-prompt-dialog'),
      backgroundColor: context.groupedBackground,
      scrollable: true,
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: 24,
      ),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: palette.accent),
          SizedBox(width: palette.spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(challengeName),
                SizedBox(height: palette.spacing.xs),
                Text(
                  '${event.user}@${event.host}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textSubtle,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        key: const Key('ssh-auth-dialog-content'),
        width: contentWidth,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (event.instructions.isNotEmpty) ...[
                Text(event.instructions),
                SizedBox(height: palette.spacing.lg),
              ],
              for (var index = 0; index < event.prompts.length; index++) ...[
                AppFieldRow(
                  label: event.prompts[index].prompt.trim().isEmpty
                      ? context.l10n.responseNumber(index + 1)
                      : event.prompts[index].prompt.trim(),
                  hint: event.prompts[index].echo
                      ? null
                      : context.l10n.responseHidden,
                  control: Semantics(
                    label: event.prompts[index].prompt.trim().isEmpty
                        ? context.l10n.responseNumber(index + 1)
                        : event.prompts[index].prompt.trim(),
                    textField: true,
                    obscured: !event.prompts[index].echo,
                    child: TextField(
                      key: Key('ssh-auth-response-$index'),
                      controller: _controllers[index],
                      autofocus: index == 0,
                      obscureText: !event.prompts[index].echo,
                      enableSuggestions: event.prompts[index].echo,
                      autocorrect: false,
                      textInputAction: index + 1 == event.prompts.length
                          ? TextInputAction.done
                          : TextInputAction.next,
                      decoration: const InputDecoration(),
                      onSubmitted: index + 1 == event.prompts.length
                          ? (_) => _submit()
                          : null,
                    ),
                  ),
                ),
                if (index + 1 < event.prompts.length)
                  SizedBox(height: palette.spacing.lg),
              ],
            ],
          ),
        ),
      ),
      actions: [
        AppActionButton(
          key: const Key('ssh-auth-cancel'),
          tone: AppActionTone.secondary,
          onPressed: () => Navigator.of(context).pop(),
          label: context.l10n.cancel,
        ),
        FilledButton(
          key: const Key('ssh-auth-submit'),
          onPressed: _submit,
          child: Text(context.l10n.continueAction),
        ),
      ],
    );
  }

  void _submit() {
    Navigator.of(context).pop(
      _controllers.map((controller) => controller.text).toList(growable: false),
    );
  }

  void _handleCancellation() {
    if (widget.cancellation?.value == true) {
      _dismissIfMounted();
    }
  }

  void _dismissIfMounted() {
    if (mounted) {
      unawaited(Navigator.of(context).maybePop());
    }
  }
}
