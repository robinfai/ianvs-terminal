import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../ui/app_ui.dart';
import '../../ai/terminal_ai_controller.dart';
import '../../sessions/session_state.dart';

class ShellApprovalScope extends InheritedWidget {
  const ShellApprovalScope({
    super.key,
    required this.controllers,
    required this.onReveal,
    required super.child,
  });

  final Map<String, TerminalAiController> controllers;
  final ValueChanged<String> onReveal;

  static ShellApprovalScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellApprovalScope>();

  List<TerminalPane> pending(Iterable<TerminalTab> tabs) => [
    if (defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.android)
      for (final tab in tabs)
        for (final pane in tab.effectivePanes)
          if (controllers[pane.sessionId]?.pending != null &&
              controllers[pane.sessionId]?.phase == AiPhase.awaitingApproval)
            pane,
  ];

  @override
  bool updateShouldNotify(ShellApprovalScope oldWidget) => true;
}

String shellApprovalLabel(BuildContext context, int count) =>
    Localizations.localeOf(context).languageCode == 'zh'
    ? '$count 个 AI 操作待确认'
    : '$count AI ${count == 1 ? 'action needs' : 'actions need'} review';

class ShellApprovalBadge extends StatelessWidget {
  ShellApprovalBadge({super.key, required TerminalTab tab})
    : tabs = [tab],
      badgeKey = 'shell-tab-approval-${tab.sessionId}';

  const ShellApprovalBadge.sidebar({super.key, required this.tabs})
    : badgeKey = 'shell-sidebar-approval';

  final Iterable<TerminalTab> tabs;
  final String badgeKey;

  @override
  Widget build(BuildContext context) {
    final scope = ShellApprovalScope.of(context);
    final pending = scope?.pending(tabs) ?? const <TerminalPane>[];
    if (pending.isEmpty) return const SizedBox.shrink();
    final label =
        '${shellApprovalLabel(context, pending.length)}\n'
        '${pending.map((p) => '${p.title} · ${p.sessionId}').join('\n')}';
    return Tooltip(
      message: label,
      child: TextButton(
        key: Key(badgeKey),
        style: TextButton.styleFrom(
          minimumSize: const Size(24, 24),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          foregroundColor: context.appTheme.textPrimary,
          backgroundColor: context.appTheme.warningContainer,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: () async {
          var target = pending.first.sessionId;
          if (pending.length > 1) {
            final box = context.findRenderObject()! as RenderBox;
            final overlay =
                Overlay.of(context).context.findRenderObject()! as RenderBox;
            final result = await showMenu<String>(
              context: context,
              position: RelativeRect.fromRect(
                box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
                Offset.zero & overlay.size,
              ),
              items: [
                for (final pane in pending)
                  PopupMenuItem(
                    value: pane.sessionId,
                    child: Text('${pane.title} · ${pane.sessionId}'),
                  ),
              ],
            );
            if (!context.mounted || result == null) return;
            target = result;
          }
          scope!.onReveal(target);
        },
        child: Semantics(label: label, child: Text('${pending.length}')),
      ),
    );
  }
}
