import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show MatrixUtils, ScrollDirection;
import 'package:flutter/services.dart';
import 'package:ianvs_agent_chat/ianvs_agent_chat.dart';
import 'package:ianvs_agent_core/ianvs_agent_core.dart';
import 'package:ianvs_design/ianvs_design.dart' show IanvsTypographyContext;
import 'package:ianvs_terminal/ianvs_terminal.dart';

import '../../ui/app_ui.dart';
import '../../ui/components/app_prompt_surface.dart';
import '../terminal_composer/command_shortcuts_dialog.dart';
import '../terminal_composer/composer_pane.dart';
import '../terminal_composer/terminal_mode.dart';
import 'ai_approval_notice.dart';
import 'ai_composer_model_menu.dart';
import 'ai_mobile_history_sheet.dart';
import 'ai_model_catalog.dart';
import 'ai_models.dart';
import 'ai_request_indicator.dart';
import 'ai_settings_dialog.dart';
import 'ai_strings.dart';
import 'ai_usage_page.dart';
import 'ios_voice_input.dart';
import 'terminal_ai_controller.dart';
import 'terminal_ai_journal.dart';
import 'terminal_ai_message.dart';
import 'terminal_ai_target_notice.dart';

export 'ai_models.dart' show AiEvidenceReference;

part 'terminal_ai_workspace_preview_adapter.dart';
part 'terminal_ai_workspace_mobile.dart';
part 'terminal_ai_workspace_composer.dart';

// One reading measure for the conversation, status and composer in each pane.
const _aiReadingWidth = 880.0;

typedef AiTimelineBuilder =
    Widget Function(
      List<CommandBlockTimelineItem> items,
      ScrollController scroll,
      ValueNotifier<bool> followTail,
    );

/// A session task occupies the main content surface. The native PTY remains
/// mounted behind this view; opening a task never changes its input target.
class TerminalAiWorkspace extends StatefulWidget {
  const TerminalAiWorkspace({
    required this.controller,
    required this.onClose,
    this.onTakeOver,
    this.active = true,
    this.canInteract,
    this.compactMobile = false,
    this.modelCatalog = const AiModelCatalog(),
    this.unifiedWorkspace = false,
    this.commandSession,
    this.targetLabel = '',
    this.timelineBuilder,
    this.onTerminalOutputWidth,
    this.onInspectContext,
    this.onShowEvidence,
    this.onOpenLink,
    this.onReconnect,
    this.onConfigureTerminal,
    this.onInspectOriginalTarget,
    this.onObserveTerminal,
    this.fullScreenTerminal = false,
    super.key,
  });
  final TerminalAiController controller;
  final AiModelCatalog modelCatalog;

  /// Collapse into read-only observation without cancelling this task.
  final VoidCallback onClose;

  /// Explicitly revoke AI input before restoring the human terminal owner.
  final VoidCallback? onTakeOver;
  final bool active;

  /// Recheck host ownership even before a visibility change has rebuilt us.
  final bool Function()? canInteract;

  /// The mobile host already owns session navigation. Opt in to its compact
  /// task/input presentation without changing standalone or desktop surfaces.
  final bool compactMobile;

  /// One input and timeline for human commands and AI tasks on every platform.
  final bool unifiedWorkspace;
  final ComposerPaneSession? commandSession;
  final String targetLabel;
  final AiTimelineBuilder? timelineBuilder;

  /// Measured chat output width, excluding journal gutter and block padding.
  final ValueChanged<double?>? onTerminalOutputWidth;
  final ValueChanged<AiBlockContext>? onInspectContext;
  final ValueChanged<AiEvidenceReference>? onShowEvidence;
  final ValueChanged<String>? onOpenLink;
  final Future<void> Function()? onReconnect;
  final Future<void> Function()? onConfigureTerminal;
  final VoidCallback? onInspectOriginalTarget;
  final VoidCallback? onObserveTerminal;
  final bool fullScreenTerminal;

  @override
  State<TerminalAiWorkspace> createState() => _TerminalAiWorkspaceState();
}

class _TerminalAiWorkspaceState extends State<TerminalAiWorkspace>
    with WidgetsBindingObserver {
  late final TextEditingController _input;
  TerminalComposerController? _commandEditor;
  final _commandField = GlobalKey<ComposerEditorState>();
  final _completionOverlay = OverlayPortalController();
  final GlobalKey _completionPortalKey = GlobalKey();
  final _completionScroll = ScrollController();
  bool _commandUpdateScheduled = false;
  bool _updatingCommandDocument = false;
  bool _commandHasDependencies = false;
  int _completionNavigation = 0;
  double _completionWidth = 320;
  String? _lastCommandLease;
  String? _submittedCommandLease;
  double? _submittedCommandHeight;
  late final CommandTimelineScrollController _scroll;
  late final FocusNode _focus;
  final _workspaceFocus = FocusNode(debugLabel: 'AI task');
  final _sendFocus = FocusNode(debugLabel: 'Send to AI');
  final _approvalFocus = FocusNode(debugLabel: 'Approve AI command');
  final _returnedActions = <String>{};
  Timer? _contextTimer;
  late String _taskId;
  int _count = 0;
  int _draftFocusRequest = 0;
  int _revision = 0;
  bool _wasBusy = false;
  bool _replyFocusAllowed = false;
  final _following = ValueNotifier<bool>(true);
  bool get _follow => _following.value;
  set _follow(bool value) {
    _following.value = value;
    c.followingOutput = value;
  }

  bool _refreshing = false;
  bool _resuming = false;
  bool _reconnecting = false;
  bool _draftEditorOpen = false;
  FlutterView? _keyboardView;
  bool _keyboardWasVisible = false;
  bool _mobileDetailsOpen = false;
  String? _mobileRecoveryNotice;
  String? _settingsNotice;
  bool _restoringPosition = false;
  bool _revalidatingPane = false;
  int _paneRevision = 0;
  int _terminalObservationRevision = 0;
  ({String taskId, AiTranscriptEntry entry})? _desktopReview;
  double? _returnOffset;
  CommandTimelineAnchor? _returnAnchor;
  int _positionRevision = 0;
  TerminalAiController get c => widget.controller;
  bool get _paneInteractive =>
      widget.active &&
      (widget.canInteract?.call() ?? true) &&
      !_revalidatingPane &&
      CommandBlockReaderHost.maybeOf(context)?.blocksInput != true;
  bool get zh => Localizations.localeOf(context).languageCode == 'zh';
  String t(String en, String cn) => zh ? cn : en;
  bool get _commandIntent =>
      _commandEditor?.historyOpen == true ||
      c
              .inputIntentDecision(
                composing: !_input.value.composing.isCollapsed,
              )
              .intent ==
          InputIntent.command;
  bool get _mobile =>
      Theme.of(context).platform == TargetPlatform.iOS ||
      Theme.of(context).platform == TargetPlatform.android;

  bool get _journal =>
      Theme.of(context).platform == TargetPlatform.macOS &&
      !widget.fullScreenTerminal;
  double get _readingWidth => _journal ? 1200 : _aiReadingWidth;
  double? _reportedOutputWidth;
  int _outputWidthRevision = 0;

  void _reportOutputWidth(double availableWidth) {
    final margin = availableWidth < 600 ? 12.0 : 40.0;
    final readingWidth = (availableWidth - margin * 2).clamp(
      0.0,
      _readingWidth,
    );
    // Journal marker gutter (36) and the flat command block's two 8px insets.
    final width = _journal
        ? (readingWidth - 52).clamp(1.0, double.infinity)
        : null;
    if (_reportedOutputWidth == width) return;
    _reportedOutputWidth = width;
    final revision = ++_outputWidthRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && revision == _outputWidthRevision) {
        widget.onTerminalOutputWidth?.call(width);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _taskId = c.taskId;
    _focus =
        widget.commandSession?.draftFocus ??
        FocusNode(debugLabel: 'AI task input');
    widget.commandSession?.addListener(_commandSessionChanged);
    _commandEditor = widget.commandSession?.createDraftEditor();
    _input = _commandEditor?.editor ?? TextEditingController();
    if (_commandEditor == null) {
      _input.text = c.draft;
    } else if (widget.commandSession?.draftDocumentId != c.taskId) {
      _commandEditor?.resetDocument(
        TextEditingValue(
          text: c.draft,
          selection: TextSelection.collapsed(offset: c.draft.length),
        ),
      );
    } else if (_input.text != c.draft) {
      _input.text = c.draft;
    }
    widget.commandSession?.draftDocumentId = c.taskId;
    _input.addListener(_saveDraft);
    _commandEditor?.addListener(_commandEditorChanged);
    _focus.addListener(_commandEditorChanged);
    _focus.addListener(_promptFocusChanged);
    _scroll = CommandTimelineScrollController(
      initialScrollOffset: c.readingOffset,
      onReadingAnchorChanged: (anchor) {
        if (!_restoringPosition && _taskId == c.taskId) {
          c.readingAnchor = (id: anchor.itemId, offset: anchor.offset);
        }
      },
    )..addListener(_savePosition);
    _follow = c.followingOutput;
    _returnedActions.addAll(
      c.transcript
          .where((entry) => entry.state == AiEntryState.accepted)
          .map((entry) => entry.id),
    );
    c.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    _contextTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (_mobile &&
          lifecycle != null &&
          lifecycle != AppLifecycleState.resumed) {
        return;
      }
      if (mounted && c.phase == AiPhase.observing) setState(() {});
      if (_refreshing || c.busy) return;
      _refreshing = true;
      try {
        await c.refreshContext();
      } finally {
        _refreshing = false;
      }
    });
    _changed();
    if (!_follow && c.readingAnchor != null) {
      unawaited(_restorePosition(_savedAnchor, c.readingOffset));
    }
  }

  CommandTimelineAnchor? get _savedAnchor => c.readingAnchor == null
      ? null
      : CommandTimelineAnchor(
          itemId: c.readingAnchor!.id,
          offset: c.readingAnchor!.offset,
          scrollOffset: c.readingOffset,
        );

  Future<void> _restorePosition(
    CommandTimelineAnchor? anchor,
    double offset,
  ) async {
    final revision = ++_positionRevision;
    _restoringPosition = true;
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || revision != _positionRevision) return;
    final restored =
        anchor != null && await _scroll.restoreReadingAnchor(anchor);
    if (!mounted || revision != _positionRevision) return;
    if (!restored && _scroll.hasClients) {
      _scroll.jumpTo(offset.clamp(0, _scroll.position.maxScrollExtent));
    }
    _restoringPosition = false;
    _savePosition();
  }

  void _saveDraft() {
    if (c.followUpEnded || _updatingCommandDocument) return;
    c.setDraft(_input.text, composing: !_input.value.composing.isCollapsed);
  }

  void _savePosition() {
    if (!_restoringPosition && _scroll.hasClients) {
      c.readingOffset = _scroll.offset;
      final anchor = _scroll.readingAnchor;
      if (anchor != null) {
        c.readingAnchor = (id: anchor.itemId, offset: anchor.offset);
      }
      if (_scroll.position.extentAfter > 48) _follow = false;
    }
  }

  AiTranscriptEntry? _lastEntry;

  bool _usageWasBusy = false;
  String? _usageLastError;
  void _changed() {
    if (!mounted) return;
    if (c.settings.usesGateway &&
        ((_usageWasBusy && !c.busy) ||
            (c.error == 'quota_exceeded' && _usageLastError != c.error))) {
      final usage = c.settings.usage;
      scheduleMicrotask(() => unawaited(usage?.refresh()));
    }
    _usageWasBusy = c.busy;
    _usageLastError = c.error;
    if (_draftFocusRequest != c.draftFocusRequest) {
      final request = c.draftFocusRequest;
      final taskId = c.taskId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            !_mobile &&
            _paneInteractive &&
            c.taskId == taskId &&
            c.draftFocusRequest == request &&
            !widget.fullScreenTerminal &&
            !c.followUpEnded &&
            ModalRoute.of(context)?.isCurrent != false) {
          _draftFocusRequest = request;
          _focus.requestFocus();
        }
      });
    }
    final switched = _taskId != c.taskId;
    final reply = c.transcript.lastOrNull;
    final finishedReply =
        !switched &&
        _wasBusy &&
        c.phase == AiPhase.idle &&
        !c.takenOver &&
        reply?.role == 'assistant';
    if (switched) _replyFocusAllowed = false;
    if (!_wasBusy && c.busy) _replyFocusAllowed = true;
    _wasBusy = c.busy;
    if (switched || c.busy || c.canApprove) _settingsNotice = null;
    if (switched) {
      _returnedActions.addAll(
        c.transcript
            .where((entry) => entry.state == AiEntryState.accepted)
            .map((entry) => entry.id),
      );
    } else {
      for (final entry in c.transcript) {
        if (entry.action?.kind == AiActionKind.sendKeys &&
            // An exit command can leave the alternate screen before its
            // receipt arrives. Observe the result using the approved target too.
            (widget.fullScreenTerminal ||
                entry.target?.alternateScreen == true) &&
            entry.state == AiEntryState.accepted &&
            _returnedActions.add(entry.id)) {
          _observeTerminalAfterFrame(
            stillCurrent: () => c.transcript.any(
              (current) =>
                  current.id == entry.id &&
                  current.state == AiEntryState.accepted,
            ),
          );
        }
      }
    }
    final changed =
        switched ||
        _count != c.transcript.length ||
        _revision != c.proposalRevision ||
        !identical(_lastEntry, reply);
    _lastEntry = reply;
    _count = c.transcript.length;
    _revision = c.proposalRevision;
    if (switched) {
      widget.commandSession?.draftDocumentId = c.taskId;
      _submittedCommandHeight = null;
      _updatingCommandDocument = true;
      _commandEditor?.resetDocument(
        TextEditingValue(
          text: c.draft,
          selection: TextSelection.collapsed(offset: c.draft.length),
        ),
      );
    }
    _updatingCommandDocument = false;
    if (_input.text != c.draft) {
      _input.value = TextEditingValue(
        text: c.draft,
        selection: TextSelection.collapsed(offset: c.draft.length),
      );
    }
    if (switched) {
      _taskId = c.taskId;
      _mobileRecoveryNotice = null;
      _follow = c.followingOutput;
      _returnOffset = null;
      _returnAnchor = null;
      unawaited(_restorePosition(_savedAnchor, c.readingOffset));
    } else if (changed && _follow) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _latest());
    }
    _syncCommandEditor();
    setState(() {});
    if (finishedReply) _restoreReplyFocus(c.taskId, reply!.id);
  }

  void _restoreReplyFocus(String taskId, String replyId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          c.taskId != taskId ||
          c.phase != AiPhase.idle ||
          c.takenOver ||
          c.transcript.lastOrNull?.id != replyId) {
        return;
      }
      final allowed = _replyFocusAllowed;
      _replyFocusAllowed = false;
      // Mobile keeps the user's keyboard state. Reading, selection, another
      // control, a modal route or an inactive window retain their input owner.
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (!allowed ||
          _mobile ||
          !widget.active ||
          !_follow ||
          widget.fullScreenTerminal ||
          (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final owner = FocusManager.instance.primaryFocus;
      if (owner == _workspaceFocus ||
          owner == _focus ||
          owner == _sendFocus ||
          owner == _approvalFocus) {
        _focus.requestFocus();
      }
    });
  }

  void _latest() {
    if (!mounted || !_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  void _observeTerminalAfterFrame({required bool Function() stillCurrent}) {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!_paneInteractive ||
        !_workspaceFocus.hasFocus ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final taskId = c.taskId;
    final paneRevision = _paneRevision;
    final observationRevision = ++_terminalObservationRevision;
    final owner = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      final currentOwner = FocusManager.instance.primaryFocus;
      if (!mounted ||
          c.taskId != taskId ||
          _paneRevision != paneRevision ||
          _terminalObservationRevision != observationRevision ||
          !_paneInteractive ||
          !_workspaceFocus.hasFocus ||
          (currentOwner != owner && currentOwner != _workspaceFocus) ||
          (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          ModalRoute.of(context)?.isCurrent == false ||
          !stillCurrent()) {
        return;
      }
      // TUI output and accepted keys can reveal their result, but neither is
      // a user request to revoke the task and acquire manual write ownership.
      _observeTerminal();
    });
  }

  @override
  void didUpdateWidget(TerminalAiWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCommandEditor();
    if (widget.active != oldWidget.active) {
      _replyFocusAllowed = false;
      if (widget.active) {
        unawaited(_revalidatePane());
      } else {
        _paneRevision++;
      }
    }
    if (widget.fullScreenTerminal &&
        !oldWidget.fullScreenTerminal &&
        !c.isUserCommand(
          c.transcript
              .where((entry) => entry.action != null)
              .lastOrNull
              ?.action,
        )) {
      _observeTerminalAfterFrame(stillCurrent: () => widget.fullScreenTerminal);
    }
  }

  Future<void> _revalidatePane() async {
    final revision = ++_paneRevision;
    _revalidatingPane = true;
    final alreadyChecking = c.checkingTerminal;
    await c.refreshContext();
    // A read started before activation cannot validate the newly active pane.
    if (alreadyChecking) await c.refreshContext();
    if (!mounted || revision != _paneRevision || !widget.active) return;
    _revalidatingPane = false;
    _changed();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _commandHasDependencies = true;
    _syncCommandEditor();
    final view = View.of(context);
    if (_keyboardView != view) {
      _keyboardView = view;
      _keyboardWasVisible = view.viewInsets.bottom > 0;
    }
  }

  @override
  void didChangeMetrics() {
    final visible = (_keyboardView?.viewInsets.bottom ?? 0) > 0;
    if (_keyboardWasVisible &&
        !visible &&
        _useCompactMobile &&
        _focus.hasFocus &&
        !_draftEditorOpen &&
        _input.value.composing.isCollapsed) {
      // System keyboard dismissal can retain Flutter's focus. Return to the
      // compact reading row without replacing the editing value or sending it.
      _focus.unfocus();
      _workspaceFocus.requestFocus();
    }
    _keyboardWasVisible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _replyFocusAllowed = false;
      _terminalObservationRevision++;
    }
  }

  @override
  void dispose() {
    _contextTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_changed);
    _input.removeListener(_saveDraft);
    _focus.removeListener(_commandEditorChanged);
    _focus.removeListener(_promptFocusChanged);
    _commandEditor?.removeListener(_commandEditorChanged);
    if (_commandEditor case final model?) {
      widget.commandSession!.releaseDraftEditor(model);
    } else {
      _input.dispose();
    }
    _completionScroll.dispose();
    _scroll.removeListener(_savePosition);
    _scroll.dispose();
    _following.dispose();
    widget.commandSession?.removeListener(_commandSessionChanged);
    if (widget.commandSession == null) _focus.dispose();
    _workspaceFocus.dispose();
    _sendFocus.dispose();
    _approvalFocus.dispose();
    super.dispose();
  }

  void _refreshMobile(VoidCallback change) {
    if (mounted) setState(change);
  }

  Future<void> _submit() async {
    if (!_paneInteractive || c.followUpEnded) return;
    if (_useCompactMobile && !_mobileCanSubmit) return;
    if (_input.value.composing.isValid && !_input.value.composing.isCollapsed) {
      return;
    }
    if (_acceptCommandCandidate()) return;
    final prompt = _input.text.trim();
    if (prompt.isEmpty) return;
    if (_commandIntent) {
      if (!c.canRunUserCommand) return;
      // Explicit execution reveals its own live block; background output and
      // AI actions still preserve the user's reading position.
      _follow = true;
      _submittedCommandHeight = _commandField.currentContext?.size?.height;
      _submittedCommandLease = _commandEditor?.readyLease;
      await c.runUserCommand(_input.text);
      return;
    }
    if (c.hasUnresolvedSubmission) {
      await c.supplement(prompt);
      return;
    }
    if (c.settings.configuration == null) {
      await _openSettings();
      return; // Configuration never sends a saved draft automatically.
    }
    if (!_mobile && !_focus.hasFocus) _workspaceFocus.requestFocus();
    if (c.busy || c.canApprove) {
      await c.supplement(prompt);
    } else {
      await c.ask(prompt);
    }
  }

  void _observeTerminal() {
    if (!_paneInteractive) return;
    _terminalObservationRevision++;
    _replyFocusAllowed = false;
    _focus.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
    (widget.onObserveTerminal ?? widget.onClose)();
  }

  void _collapseTask() {
    if (!_paneInteractive) return;
    _terminalObservationRevision++;
    _replyFocusAllowed = false;
    _focus.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
    widget.onClose();
  }

  Future<void> _expandDraft() async {
    if (_draftEditorOpen || c.followUpEnded || !_paneInteractive) return;
    final owner = c;
    _input.value = _input.value.copyWith(composing: TextRange.empty);
    _focus.unfocus();
    final taskId = owner.taskId;
    final revision = owner.draftRevision;
    final original = _input.value;
    final choice = owner.inputIntentChoice;
    bool current() =>
        mounted &&
        _paneInteractive &&
        !owner.followUpEnded &&
        identical(c, owner) &&
        owner.taskId == taskId &&
        owner.draftRevision == revision &&
        _input.value == original &&
        owner.inputIntentChoice == choice;
    _draftEditorOpen = true;
    _replyFocusAllowed = false;
    try {
      final result = await showComposerDraftEditor(
        context,
        initialValue: original,
        initialIntentChoice: choice,
        resolveIntent: (value, intent) => owner.previewInputIntent(
          value.text,
          intent,
          composing: !value.composing.isCollapsed,
        ),
        targetLabel: '${widget.targetLabel} · ${owner.context?.cwd ?? ''}',
        chinese: zh,
        textStyle: Theme.of(context).textTheme.bodyLarge,
        editorHint: Theme.of(context).platform == TargetPlatform.iOS
            ? (focused) => focused
                  ? t('Unsent draft', '尚未发送的草稿')
                  : t('Tap to type, hold to speak…', '轻点输入，长按说话…')
            : null,
        editorWrapper: Theme.of(context).platform == TargetPlatform.iOS
            ? (controller, focusNode, enabled, child) => IosVoiceInput(
                controller: controller,
                focusNode: focusNode,
                enabled: enabled,
                chinese: zh,
                child: child,
              )
            : null,
        canChooseCommand: () =>
            !owner.busy &&
            owner.pending == null &&
            owner.attachments.isEmpty &&
            !widget.fullScreenTerminal,
        isCurrent: current,
        stateChanges: owner,
      );
      if (result != null && current()) {
        // Set the whole editing value first. The existing listener saves its
        // text, and the synchronous controller notification retains selection.
        _input.value = result.value;
        owner.chooseInputIntent(result.intentChoice);
      }
    } finally {
      _draftEditorOpen = false;
      if (mounted) _focus.unfocus();
    }
  }

  Future<void> _openUsage() async {
    final usage = c.settings.usage;
    if (usage != null) await showAiUsage(context, usage);
  }

  Future<void> _openSettings() => showAiSettings(
    context,
    c.settings,
    onSaved: (saved) {
      if (!mounted) return;
      setState(() {
        _settingsNotice = saved
            ? t('AI connection saved. Task not sent.', 'AI 连接已保存，任务尚未发送。')
            : t('AI connection configuration removed.', 'AI 连接配置已移除。');
      });
    },
  );

  String get _status => c.restoredHistory
      ? t(
          'Restored history · read-only snapshots; running outcomes unverified',
          '已恢复历史 · 只读快照；原运行结果需核对',
        )
      : c.followUpEnded
      ? c.hasUnresolvedSubmission
            ? t(
                'Follow-up ended · original outcome remains unknown',
                '已结束跟进 · 原提交结果仍未知',
              )
            : t('Follow-up ended · read-only', '已结束跟进 · 只读')
      : c.hasUnresolvedSubmission
      ? t('Submission unknown · check original receipt', '提交状态未知 · 请检查原回执')
      : c.terminalError != null
      ? t('Terminal unavailable · check its status', '终端暂不可用 · 请检查状态')
      : c.targetChanged
      ? t('Target changed · choose where to continue', '目标已变化 · 请确认继续位置')
      : _settingsNotice != null
      ? _settingsNotice!
      : c.interrupting
      ? t('Checking command interruption…', '正在核对命令中断结果…')
      : switch (c.phase) {
          AiPhase.thinking => t('Thinking…', '正在思考…'),
          AiPhase.connecting => t('Connecting to model…', '正在连接模型…'),
          AiPhase.waitingForFirstToken => t(
            'Waiting for first token…',
            '等待首个 Token…',
          ),
          AiPhase.generating => t('Generating…', '正在生成…'),
          AiPhase.reviewing => t('Reviewing command safety…', '正在审核命令…'),
          AiPhase.executing => t('Checking submission…', '正在核对提交…'),
          AiPhase.observing => t(
            'Waiting ${c.waitStartedAt == null ? 0 : DateTime.now().difference(c.waitStartedAt!).inSeconds}s · ${c.lastOutputAt == null ? "no new output observed" : "last output ${DateTime.now().difference(c.lastOutputAt!).inSeconds}s ago"}',
            '已等待 ${c.waitStartedAt == null ? 0 : DateTime.now().difference(c.waitStartedAt!).inSeconds} 秒 · ${c.lastOutputAt == null ? "尚未观察到新输出" : "最近输出在 ${DateTime.now().difference(c.lastOutputAt!).inSeconds} 秒前"}',
          ),
          AiPhase.awaitingApproval => t('One action needs review', '有一条命令待确认'),
          AiPhase.failed =>
            c.error == 'step_limit'
                ? t(
                    'Turn paused · continue from current state',
                    '本轮已暂停 · 可从当前状态继续',
                  )
                : t('Needs attention', '需要处理'),
          AiPhase.idle =>
            c.generationCancelled
                ? t(
                    'Generation cancelled · command is not interrupted',
                    '已取消生成 · 命令未被中断',
                  )
                : c.takenOver
                ? t('AI paused · command is not interrupted', 'AI 已暂停 · 命令未被中断')
                : c.transcript.isEmpty
                ? t('Ready for your task', '等待你的任务')
                : t('Response received', '已收到回复'),
        };

  // Elapsed seconds remain visible without turning every timer tick into a
  // screen-reader announcement. Only meaningful task phases change this label.
  String get _announcedStatus =>
      c.phase == AiPhase.observing &&
          !c.targetChanged &&
          !c.hasUnresolvedSubmission &&
          c.terminalError == null
      ? t('AI is observing the terminal', 'AI 正在观察终端')
      : _status;

  String _contextRange(AiBlockContext block) {
    if (block.outputRanges.isNotEmpty) {
      return t(
        '${block.includedLineCount} lines · ${block.outputRanges.length} ranges',
        '${block.includedLineCount} 行 · ${block.outputRanges.length} 个片段',
      );
    }
    if (block.outputEndLine == null) return t('Output snapshot', '输出快照');
    if (block.includedLineCount == 0) return t('No output', '无输出');
    final rows = '${block.outputStartLine + 1}–${block.outputEndLine}';
    return block.totalLines == null
        ? t('Lines $rows', '第 $rows 行')
        : t(
            'Lines $rows of ${block.totalLines}',
            '第 $rows 行，共 ${block.totalLines} 行',
          );
  }

  Widget _emptyState() => _useCompactMobile
      ? Padding(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(
                  widget.unifiedWorkspace
                      ? 'Run a command, or ask AI.'
                      : 'Describe a task, or attach command output.',
                  widget.unifiedWorkspace ? '输入命令，或向 AI 提问。' : '描述任务，或附上命令输出。',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 224),
                child: Text(
                  t(
                    'AI actions are reviewed before execution.',
                    'AI 提出的终端动作\n将在执行前单独审阅。',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    height: 1.45,
                    color: context.appTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        )
      : Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            t(
              'Describe a task, or attach command output. AI actions are reviewed before execution.',
              '描述任务，或附上命令输出。AI 提出的终端动作将在执行前单独审阅。',
            ),
          ),
        );

  Widget _contextChip(AiBlockContext block, {bool removable = false}) {
    final taskId = c.taskId;
    final range = _contextRange(block);
    final coverage = [
      if (block.toJson()['output_truncated'] == true)
        t('Partial output', '仅含部分输出'),
      if (block.evicted) t('Earlier output evicted', '早期输出已淘汰'),
    ].join(' · ');
    return InputChip(
      avatar: const Icon(Icons.terminal_outlined, size: 16),
      label: ConstrainedBox(
        // RawChip derives its content height from the label, then positions
        // the independent deletion slot within that height.
        constraints: BoxConstraints(
          minHeight: _journal ? 28 : 44,
          maxWidth: 260,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(block.command, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (!_journal)
              Text(
                range,
                key: const Key('ai-context-range'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            if (coverage.isNotEmpty)
              Text(
                coverage,
                key: const Key('ai-context-coverage'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
      tooltip:
          '${block.cwd}\n${block.command}\n$range'
          '${coverage.isEmpty ? '' : '\n$coverage'}',
      deleteIcon: Icon(
        Icons.cancel,
        key: ValueKey('ai-context-delete-${block.id}'),
        size: 18,
      ),
      deleteIconBoxConstraints: BoxConstraints.tightFor(
        width: _journal ? 28 : 44,
        height: _journal ? 28 : 44,
      ),
      onPressed: () => _inspect(block),
      onDeleted: !removable || c.followUpEnded || !_paneInteractive
          ? null
          : () {
              if (c.taskId != taskId || c.followUpEnded || !_paneInteractive) {
                return;
              }
              final index = c.attachments.indexOf(block);
              if (index >= 0) c.removeAttachment(index);
            },
    );
  }

  void _inspect(AiBlockContext block) {
    if (widget.onInspectContext case final callback?) {
      callback(block);
      return;
    }
    unawaited(
      showDialog<void>(
        context: context,
        animationStyle: appDialogAnimation(context),
        builder: (context) => AlertDialog(
          title: Text(t('Attached output snapshot', '已附加的输出快照')),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SelectableText(
                    block.command,
                    style: context.ianvsTypography.code.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${t('Directory: ', '目录：')}${block.cwd}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    '${t('Source: ', '来源：')}${block.sourceSessionId ?? ''} / ${block.sourceContextId ?? ''} · ${block.id ?? ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(_contextRange(block)),
                  if (block.evicted)
                    Text(
                      t(
                        'Earlier output has been evicted from terminal history.',
                        '更早的输出已从终端历史中淘汰。',
                      ),
                    ),
                  Text(
                    t('Exit ', '退出码 ') + (block.exitCode?.toString() ?? '?'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: block.exitCode != null && block.exitCode != 0
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                  ),
                  if (block.toJson()['output_truncated'] == true)
                    Text(
                      t(
                        'This snapshot contains only the indicated retained range.',
                        '该快照只包含所示的保留范围。',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 12),
                  if (block.outputRanges.isEmpty)
                    SelectableText(
                      block.output,
                      style: context.ianvsTypography.code,
                    ),
                  for (final range in block.outputRanges) ...[
                    Text(
                      t(
                        'Lines ${range.startLine + 1}–${range.endLine}',
                        '第 ${range.startLine + 1}–${range.endLine} 行',
                      ),
                    ),
                    SelectableText(
                      range.output,
                      style: context.ianvsTypography.code,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Close', '关闭')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _entry(AiTranscriptEntry entry, bool narrow) {
    if (entry.action != null) return _proposal(entry, narrow);
    if (entry.agentContent case final content?) {
      final execution = c.executionForAgentContent(content);
      final rawInput = content.metadata['rawInput'];
      final terminalTool =
          rawInput is Map && rawInput['server'] == 'trail_terminal';
      final body = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _journal ? 8 : 16,
          vertical: 8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (content.metadata['kind'] == 'plan')
              ChatPlanCard(message: content)
            else if (content.role == ChatMessageRole.tool)
              ChatToolCard(
                key: ValueKey(entry.id),
                message: content,
                showDetails: !terminalTool,
                expanded: c.isAgentContentExpanded(entry.id),
                onExpandedChanged: (expanded) =>
                    c.setAgentContentExpanded(entry.id, expanded),
              )
            else
              TerminalAiMessage(
                text: content.text,
                onOpenLink: widget.onOpenLink,
              ),
            if (execution != null)
              TextButton.icon(
                key: ValueKey('ai-tool-receipt-${entry.id}'),
                onPressed: () {
                  _follow = false;
                  unawaited(
                    _restorePosition(
                      CommandTimelineAnchor(
                        itemId: execution.entry.id,
                        offset: 0,
                        scrollOffset: _scroll.hasClients ? _scroll.offset : 0,
                      ),
                      _scroll.hasClients ? _scroll.offset : 0,
                    ),
                  );
                },
                icon: const Icon(Icons.terminal_outlined, size: 16),
                label: Text(t('View terminal operation', '查看终端操作')),
              ),
          ],
        ),
      );
      return _journal
          ? TerminalAiJournalRow(
              itemId: entry.id,
              icon: content.role == ChatMessageRole.tool
                  ? Icons.terminal_outlined
                  : Icons.auto_awesome_outlined,
              child: body,
            )
          : body;
    }
    final evidence = entry.role == 'assistant' && widget.onShowEvidence != null
        ? _evidence(entry).toList()
        : const <AiEvidenceReference>[];
    // Source markers are protocol metadata, not user-facing prose. Preserve
    // the raw transcript, but do not expose malformed/unknown markers as if
    // they were evidence. Only validated numeric references become buttons.
    final message = entry.role == 'assistant' && widget.onShowEvidence != null
        ? entry.text.replaceAll(RegExp(r'\[block:[^\]\r\n]*\]'), '')
        : entry.text;
    return TerminalAiMessageFrame(
      entryId: entry.id,
      isUser: entry.role == 'user',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (entry.role == 'assistant')
            TerminalAiMessage(
              text: message.trim(),
              onOpenLink: widget.onOpenLink,
            )
          else
            SelectableText(
              message.trim(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          if (entry.state == AiEntryState.deferred) ...[
            const SizedBox(height: 8),
            Text(
              t(
                'Saved, not sent. Check the original submission, then explicitly continue.',
                '已暂存，尚未发送。先检查原提交，再明确继续。',
              ),
            ),
            if (!c.followUpEnded)
              TextButton(
                key: ValueKey('ai-discard-supplement-${entry.id}'),
                onPressed: !_paneInteractive
                    ? null
                    : () {
                        if (_paneInteractive && !c.followUpEnded) {
                          c.discardDeferredSupplement(entry.id);
                        }
                      },
                child: Text(t('Remove saved requirement', '移除暂存要求')),
              ),
          ],
          if (entry.role == 'user' && entry.state == AiEntryState.revoked)
            Text(
              t(
                'Saved requirement withdrawn; it was not sent.',
                '暂存要求已撤销，未发送。',
              ),
            ),
          if (entry.role == 'assistant' && widget.onShowEvidence != null)
            Wrap(
              spacing: 8,
              children: [
                for (final ref in evidence)
                  TextButton.icon(
                    key: ValueKey(
                      'ai-evidence-${ref.id}-${ref.startLine}-${ref.endLine}',
                    ),
                    onPressed: () {
                      _follow = false;
                      widget.onShowEvidence!(ref);
                    },
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: Text(
                      t(
                        'Evidence · ${ref.startLine + 1}–${ref.endLine}',
                        '证据 · ${ref.startLine + 1}–${ref.endLine} 行',
                      ),
                    ),
                  ),
              ],
            ),
          if (entry.contexts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final block in entry.contexts) _contextChip(block),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Iterable<AiEvidenceReference> _evidence(AiTranscriptEntry entry) sync* {
    // Only the frozen request can establish provenance. Looking up today's
    // last block would silently rebind old replies after eviction/reconnection.
    final supplied = entry.suppliedEvidence;
    if (supplied == null) return;
    final seen = <(String, int, int)>{};
    for (final match in RegExp(
      r'\[block:([^:\]\s]{1,128}):(\d+)-(\d+)\]',
    ).allMatches(entry.text)) {
      final id = match[1]!;
      final first = int.tryParse(match[2]!);
      final last = int.tryParse(match[3]!);
      if (first == null || last == null || first < 1 || last < first) continue;
      final origins = supplied
          .where(
            (r) =>
                r.id == id &&
                (r.sessionId == c.context?.sessionId ||
                    c.retainsSource(r.sessionId)) &&
                first >= r.first &&
                last <= r.last,
          )
          .toList(growable: false);
      // A model may cite a range repeatedly or cite different ranges starting
      // on the same row. Deduplicate complete ranges, retaining every origin
      // for ambiguity checks, and keep distinct ranges independently usable.
      if (origins.isNotEmpty && seen.add((id, first, last))) {
        yield (id: id, startLine: first - 1, endLine: last, origins: origins);
        if (seen.length == 20) break;
      }
    }
  }

  Widget _proposal(
    AiTranscriptEntry entry,
    bool narrow, {
    bool reviewPage = false,
  }) {
    final action = entry.action!;
    final taskId = c.taskId;
    final active =
        _paneInteractive &&
        (_desktopReview == null || reviewPage) &&
        c.canApprove &&
        c.pending?.id == action.id &&
        c.proposalRevision == entry.revision &&
        entry.state == AiEntryState.proposed;
    final label = switch (entry.state) {
      AiEntryState.proposed =>
        c.phase == AiPhase.reviewing && c.pending?.id == action.id
            ? t('Reviewing command safety…', '正在审核命令…')
            : t('Awaiting review', '待确认'),
      AiEntryState.submitted => t('Submitting', '提交中'),
      AiEntryState.accepted => t('Input submitted', '输入已提交'),
      AiEntryState.interrupted => t('Input partially submitted', '输入已部分提交'),
      AiEntryState.unknown => t('Submission outcome unknown', '提交结果未知'),
      AiEntryState.rejected => t('Declined', '已拒绝'),
      _ => t('Revoked', '已撤销'),
    };
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.usesAppleGroups ? 6 : 16,
        vertical: 12,
      ),
      child: Container(
        key: ValueKey('ai-proposal-${entry.id}'),
        decoration: BoxDecoration(
          color: context.groupedSurface,
          borderRadius: BorderRadius.circular(
            context.usesAppleGroups ? 16 : 10,
          ),
          border: context.usesAppleGroups
              ? null
              : Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: context.usesAppleGroups ? .5 : 1,
                ),
        ),
        padding: const EdgeInsets.all(12),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (entry.state == AiEntryState.proposed) ...[
                    Icon(
                      Icons.circle,
                      size: 10,
                      color: context.appTheme.warning,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: entry.state == AiEntryState.proposed
                            ? context.appTheme.warning
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: entry.userEdited
                          ? t(
                              'Original purpose (verify after editing): ',
                              '原始目的（修改后请核对）：',
                            )
                          : context.usesAppleGroups
                          ? ''
                          : t('Purpose: ', '目的：'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    TextSpan(
                      text: action.reason,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (entry.userEdited) ...[
                const SizedBox(height: 8),
                Text(
                  t(
                    'You edited this command. Review it again before running.',
                    '命令已由你修改，请重新核对后再执行。',
                  ),
                  key: const Key('ai-user-edited-notice'),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                context.usesAppleGroups && !reviewPage
                    ? '${entry.target?.targetLabel.isNotEmpty == true ? entry.target!.targetLabel : entry.target?.sessionId ?? ''} · ${entry.target?.cwd ?? ''}'
                    : '${t('Target: ', '执行目标：')}${entry.target?.targetLabel.isNotEmpty == true ? entry.target!.targetLabel : entry.target?.sessionId ?? ''} · ${t('Directory: ', '目录：')}${entry.target?.cwd ?? ''}',
                key: const Key('ai-action-target'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                action.kind == AiActionKind.runCommand
                    ? t('Command', '命令')
                    : t('Terminal input', '终端按键'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.appTheme.canvas,
                  border: Border.all(color: context.appTheme.borderStrong),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  action.preview,
                  key: active ? const Key('ai-action-preview') : null,
                  minLines: 1,
                  maxLines: null,
                  style: context.ianvsTypography.code.copyWith(fontSize: 15),
                ),
              ),
              if (entry.approvalReview case final review?) ...[
                const Divider(height: 24),
                AiApprovalNotice(
                  key: ValueKey('ai-approval-review-${entry.id}'),
                  review: review,
                  pending: entry.state == AiEntryState.proposed,
                  confirmed:
                      entry.state == AiEntryState.accepted ||
                      entry.state == AiEntryState.interrupted ||
                      entry.state == AiEntryState.submitted ||
                      entry.state == AiEntryState.unknown,
                ),
              ],
              if (entry.inputProgress case final progress?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    t(
                      '${progress.sent} of ${progress.total} input steps were sent. '
                          '${progress.writeUncertain ? 'The next step has an unknown outcome. ' : ''}'
                          'Continuing reads the current screen; sent input and remaining steps are not replayed automatically.',
                      '已发送 ${progress.sent}/${progress.total} 步输入。'
                          '${progress.writeUncertain ? '下一步的发送结果未知。' : ''}'
                          '继续任务会重新读取屏幕，不会自动重发已发送或剩余输入。',
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (!active &&
                  entry.inputProgress == null &&
                  (entry.state == AiEntryState.unknown ||
                      entry.statusReason != null))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    entry.state == AiEntryState.unknown
                        ? t(
                            'This command may already have run. Check its original receipt before continuing; it will not be sent again.',
                            '此命令可能已经执行。继续前请核对原提交回执，不会再次发送此命令。',
                          )
                        : t(
                            'This proposal cannot be executed. Continue to read current state.',
                            '此提案已失效，继续任务时会重新读取当前状态。',
                          ),
                    key: ValueKey('ai-proposal-status-${entry.id}'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (active && !reviewPage) ...[
                const SizedBox(height: 16),
                if (narrow && !reviewPage)
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      TextButton(
                        key: const Key('ai-reject'),
                        style: TextButton.styleFrom(
                          foregroundColor: context.appTheme.danger,
                        ),
                        onPressed: () {
                          if (_canActOn(entry, taskId)) c.reject();
                        },
                        child: Text(t('Decline', '拒绝')),
                      ),
                      FilledButton(
                        key: const Key('ai-review-action'),
                        style: context.usesAppleGroups
                            ? FilledButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              )
                            : null,
                        onPressed: () => _review(entry),
                        child: Text(t('Review full command', '审阅完整命令')),
                      ),
                    ],
                  )
                else
                  _proposalActions(entry),
              ],
            ],
          ),
        ),
      ),
    );
  }

  bool _canActOn(AiTranscriptEntry entry, String taskId) =>
      mounted &&
      _paneInteractive &&
      c.taskId == taskId &&
      c.canApprove &&
      c.pending?.id == entry.action?.id &&
      c.proposalRevision == entry.revision &&
      c.transcript.any(
        (current) =>
            current.id == entry.id &&
            current.revision == entry.revision &&
            current.state == AiEntryState.proposed,
      );

  Widget _proposalActions(
    AiTranscriptEntry entry, {
    VoidCallback? close,
    ValueChanged<AiTranscriptEntry>? onEdited,
  }) {
    final taskId = c.taskId;
    final enabled = _canActOn(entry, taskId);
    return Wrap(
      alignment: _mobile ? WrapAlignment.spaceBetween : WrapAlignment.end,
      spacing: 8,
      runSpacing: 6,
      children: [
        if (entry.action!.kind == AiActionKind.runCommand)
          TextButton.icon(
            key: const Key('ai-edit-action'),
            onPressed: enabled
                ? () {
                    if (_canActOn(entry, taskId)) {
                      unawaited(_edit(entry, onEdited: onEdited));
                    }
                  }
                : null,
            icon: const Icon(Icons.edit_outlined, size: 17),
            label: Text(t('Edit', '编辑')),
          ),
        TextButton(
          key: const Key('ai-reject'),
          style: TextButton.styleFrom(foregroundColor: context.appTheme.danger),
          onPressed: enabled
              ? () {
                  if (!_canActOn(entry, taskId)) return;
                  c.reject();
                  close?.call();
                }
              : null,
          child: Text(t('Decline', '拒绝')),
        ),
        FilledButton(
          key: const Key('ai-approve'),
          focusNode: _approvalFocus,
          onPressed: enabled
              ? () {
                  if (!_canActOn(entry, taskId)) return;
                  final paneRevision = _paneRevision;
                  // The approval button disappears on submit. Give its keyboard
                  // ownership to the task, not a previously tabbed text region.
                  if (!_mobile) _workspaceFocus.requestFocus();
                  unawaited(
                    c.approve(
                      revision: entry.revision,
                      canSubmit: () =>
                          mounted &&
                          _paneInteractive &&
                          _paneRevision == paneRevision &&
                          c.taskId == taskId,
                    ),
                  );
                  close?.call();
                }
              : null,
          child: Text(t('Run once', '执行一次')),
        ),
      ],
    );
  }

  Future<void> _edit(
    AiTranscriptEntry entry, {
    ValueChanged<AiTranscriptEntry>? onEdited,
  }) async {
    final taskId = c.taskId;
    if (!mounted || !_canActOn(entry, taskId)) return;
    final editor = TextEditingController(text: entry.action!.command);
    String? error;
    final value = await showDialog<String>(
      context: context,
      animationStyle: appDialogAnimation(context),
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) => AlertDialog(
          title: Text(t('Edit proposal', '编辑提案')),
          content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('ai-edit-command'),
                    controller: editor,
                    minLines: 3,
                    maxLines: 12,
                    autofocus: true,
                    style: context.ianvsTypography.code,
                    decoration: InputDecoration(errorText: error),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'Saving creates a new revision for review. It does not execute.',
                      '保存后需要重新审阅，不会直接执行。',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            AppActionButton(
              tone: AppActionTone.secondary,
              onPressed: () => Navigator.pop(dialogContext),
              label: t('Cancel', '取消'),
            ),
            FilledButton(
              key: const Key('ai-save-edit'),
              onPressed: () {
                try {
                  if (!_canActOn(entry, taskId)) {
                    update(
                      () => error = t('The proposal changed.', '提案已更新或撤销。'),
                    );
                    return;
                  }
                  c.editPendingCommand(editor.text, revision: entry.revision);
                  final replacement = c.transcript.lastOrNull;
                  if (replacement != null &&
                      replacement.userEdited &&
                      replacement.revision == entry.revision + 1 &&
                      _canActOn(replacement, taskId)) {
                    onEdited?.call(replacement);
                  }
                  Navigator.pop(dialogContext, editor.text);
                } on AiFailure catch (failure) {
                  update(() => error = aiErrorText(failure.code, zh));
                }
              },
              child: Text(t('Save for review', '保存并重新审阅')),
            ),
          ],
        ),
      ),
    );
    // The dialog may still animate out using this controller.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    editor.dispose();
    if (value != null && mounted) _focus.unfocus();
  }

  Future<void> _review(AiTranscriptEntry entry) async {
    final taskId = c.taskId;
    if (!_canActOn(entry, taskId)) return;
    _focus.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    if (!mounted || !_canActOn(entry, taskId)) return;
    _replyFocusAllowed = false;
    if (!_mobile) {
      setState(() => _desktopReview = (taskId: taskId, entry: entry));
      _workspaceFocus.requestFocus();
      return;
    }
    var reviewedEntry = entry;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeContext) => StatefulBuilder(
          builder: (routeContext, update) => Scaffold(
            backgroundColor: routeContext.usesAppleGroups
                ? routeContext.groupedBackground
                : null,
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: SafeArea(
                child: AppMobileHeader(
                  title: t('Review command', '审阅命令'),
                  leading: IconButton(
                    key: const Key('ai-review-back'),
                    tooltip: t('Return to task', '返回任务'),
                    onPressed: () => Navigator.pop(routeContext),
                    icon: const Icon(Icons.chevron_left),
                  ),
                ),
              ),
            ),
            body: SafeArea(
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => _reviewBody(
                  reviewedEntry,
                  taskId,
                  () => Navigator.pop(routeContext),
                  onEdited: (next) => update(() => reviewedEntry = next),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _closeDesktopReview() {
    if (!mounted || !widget.active) return;
    setState(() => _desktopReview = null);
    _workspaceFocus.requestFocus();
  }

  Widget _reviewBody(
    AiTranscriptEntry entry,
    String taskId,
    VoidCallback close, {
    ValueChanged<AiTranscriptEntry>? onEdited,
  }) {
    final current = c.taskId == taskId
        ? c.transcript.where((item) => item.id == entry.id).firstOrNull
        : null;
    if (current == null ||
        current.revision != entry.revision ||
        current.state != AiEntryState.proposed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              t(
                'The proposal changed. Return to review its latest revision.',
                '提案已更新或撤销，请返回重新审阅。',
              ),
            ),
            TextButton(
              onPressed: close,
              child: Text(t('Return to task', '返回任务')),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        if (!_paneInteractive)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              widget.active
                  ? t('Checking this pane’s original target…', '正在核对该窗格的原执行目标…')
                  : t(
                      'Select this pane to review or approve.',
                      '选中此窗格后可审阅和批准。',
                    ),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            key: const Key('ai-review-scroll'),
            child: _proposal(current, false, reviewPage: true),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: _proposalActions(current, close: close, onEdited: onEdited),
          ),
        ),
      ],
    );
  }

  Widget _desktopReviewSurface() {
    final review = _desktopReview!;
    return Material(
      key: const Key('ai-desktop-review'),
      color: context.appTheme.canvas,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t('Review command', '审阅命令'),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  key: const Key('ai-review-back'),
                  tooltip: t('Return to task', '返回任务'),
                  onPressed: widget.active ? _closeDesktopReview : null,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _reviewBody(
              review.entry,
              review.taskId,
              _closeDesktopReview,
              onEdited: (next) => setState(
                () => _desktopReview = (taskId: review.taskId, entry: next),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewPresentation(Widget task) => Stack(
    fit: StackFit.expand,
    children: [
      Offstage(
        offstage: _desktopReview != null,
        child: ExcludeFocus(excluding: _desktopReview != null, child: task),
      ),
      if (_desktopReview != null)
        Positioned.fill(child: _desktopReviewSurface()),
    ],
  );

  Widget _historyButton(bool compact) => PopupMenuButton<String>(
    popUpAnimationStyle: appDialogAnimation(context),
    tooltip: t('Session tasks', '会话任务'),
    icon: Icon(
      Icons.history_outlined,
      size: 18,
      semanticLabel: t('Session tasks', '会话任务'),
    ),
    onSelected: (id) {
      if (id == 'settings') {
        unawaited(_openSettings());
      } else {
        _savePosition();
        c.selectTask(id);
      }
    },
    itemBuilder: (_) => [
      for (final (index, task) in c.tasks.where((task) => task.started).indexed)
        PopupMenuItem(
          value: task.id,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                task.title.isNotEmpty
                    ? task.title
                    : task.commandName.isNotEmpty
                    ? task.commandName
                    : task.draft.isNotEmpty
                    ? t('Draft', '草稿')
                    : t('New task', '新任务'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${t('Task', '任务')} ${index + 1}${task.followUpEnded ? t(' · Follow-up ended', ' · 已结束跟进') : ''}${task.id == c.taskId ? t(' · Current', ' · 当前') : ''}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.appTheme.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      if (compact) ...[
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'settings',
          child: Text(t('AI connection', 'AI 连接')),
        ),
      ],
    ],
  );

  Widget _journalHeader(bool compact) => LayoutBuilder(
    builder: (context, bounds) {
      final title = Text(
        c.taskTitle.isEmpty ? t('New task', '新任务') : c.taskTitle,
        key: const Key('ai-journal-title'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      );
      final actions = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _historyButton(false),
          IconButton(
            key: const Key('ai-new-task'),
            tooltip: t('New task', '新任务'),
            onPressed: () {
              _savePosition();
              c.newTask();
            },
            icon: Icon(
              AppIcons.add,
              size: 18,
              semanticLabel: t('New task', '新任务'),
            ),
          ),
          Semantics(
            container: true,
            child: PopupMenuButton<String>(
              key: const Key('ai-header-more'),
              position: PopupMenuPosition.under,
              tooltip: t('More task actions', '更多任务操作'),
              popUpAnimationStyle: appDialogAnimation(context),
              icon: Icon(
                AppIcons.more,
                size: 18,
                semanticLabel: t('More task actions', '更多任务操作'),
              ),
              onSelected: (value) {
                switch (value) {
                  case 'settings':
                    unawaited(_openSettings());
                  case 'usage':
                    unawaited(_openUsage());
                  case 'observe':
                    _observeTerminal();
                  case 'close':
                    _collapseTask();
                }
              },
              itemBuilder: (_) => [
                if (widget.onTakeOver == null)
                  PopupMenuItem(
                    value: 'close',
                    key: const Key('ai-close'),
                    child: Text(
                      t('Collapse to read-only terminal', '收起并只读查看终端'),
                    ),
                  ),
                PopupMenuItem(
                  value: 'settings',
                  key: const Key('ai-open-settings'),
                  child: Text(t('AI connection', 'AI 连接')),
                ),
                if (c.settings.usesGateway)
                  PopupMenuItem(
                    value: 'usage',
                    key: const Key('ai-open-usage'),
                    child: Text(t('AI quota and usage', 'AI 额度与用量')),
                  ),
              ],
            ),
          ),
        ],
      );
      return Padding(
        key: const Key('ai-journal-header'),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(child: title),
              actions,
            ],
          ),
        ),
      );
    },
  );

  Widget _header(bool compact, {bool singleRow = false}) => _journal
      ? _journalHeader(compact)
      : Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            singleRow ? 0 : 4,
            4,
            singleRow ? 0 : 4,
          ),
          child: SizedBox(
            height: singleRow ? 44 : null,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!singleRow || !widget.fullScreenTerminal)
                        Text(
                          c.taskTitle.isEmpty
                              ? t('Terminal / New task', '终端 / 新任务')
                              : c.taskTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      if (widget.fullScreenTerminal)
                        Tooltip(
                          message:
                              c.context?.runningCommand ??
                              t('Full-screen terminal', '全屏终端'),
                          child: Text(
                            t(
                              'Terminal program: ${c.context?.runningCommand ?? "Full-screen terminal"}',
                              '终端程序：${c.context?.runningCommand ?? "全屏终端"}',
                            ),
                            key: const Key('ai-terminal-program'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      if (compact && !_inlineActivity)
                        Semantics(
                          container: true,
                          liveRegion: true,
                          label: _announcedStatus,
                          excludeSemantics: true,
                          child: Tooltip(
                            message: _status,
                            child: Text(
                              _status,
                              key: const Key('ai-task-status'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (singleRow && c.attachments.isNotEmpty)
                  _pendingContexts(compact: true),
                if (!singleRow || c.attachments.isEmpty)
                  _historyButton(compact),
                if (singleRow)
                  _hideKeyboardButton()
                else
                  IconButton(
                    key: const Key('ai-new-task'),
                    tooltip: t('New task', '新任务'),
                    onPressed: () {
                      _savePosition();
                      c.newTask();
                    },
                    icon: Icon(
                      Icons.add,
                      size: 20,
                      semanticLabel: t('New task', '新任务'),
                    ),
                  ),
                if (!compact && c.settings.usesGateway)
                  IconButton(
                    key: const Key('ai-open-usage'),
                    tooltip: t('AI quota and usage', 'AI 额度与用量'),
                    onPressed: _openUsage,
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                  ),
                if (!compact)
                  IconButton(
                    key: const Key('ai-open-settings'),
                    tooltip: t('AI connection', 'AI 连接'),
                    onPressed: _openSettings,
                    icon: Icon(
                      Icons.settings_outlined,
                      semanticLabel: t('AI connection', 'AI 连接'),
                    ),
                  ),
                if (singleRow) _taskActions(includeInlineActions: true),
                IconButton(
                  key: const Key('ai-close'),
                  tooltip: t('Collapse to read-only terminal', '收起并只读查看终端'),
                  onPressed: _collapseTask,
                  icon: Icon(
                    Icons.close,
                    semanticLabel: t(
                      'Collapse to read-only terminal',
                      '收起并只读查看终端',
                    ),
                  ),
                ),
                if (widget.onObserveTerminal != null)
                  IconButton(
                    key: const Key('ai-observe-terminal'),
                    tooltip: t('View terminal (read-only)', '只读查看终端'),
                    onPressed: _observeTerminal,
                    icon: Icon(
                      Icons.visibility_outlined,
                      semanticLabel: t('View terminal (read-only)', '只读查看终端'),
                    ),
                  ),
              ],
            ),
          ),
        );

  Widget _historyResumeButton() => Padding(
    padding: const EdgeInsets.all(16),
    child: FilledButton.icon(
      key: const Key('ai-history-resume'),
      onPressed: _resuming || !_paneInteractive ? null : _restoreHistoricalTask,
      icon: const Icon(Icons.play_arrow_rounded),
      label: Text(
        _resuming ? t('Restoring…', '恢复中…') : t('Resume task', '恢复任务'),
      ),
    ),
  );

  Future<void> _restoreHistoricalTask() async {
    final owner = c;
    final id = c.taskId;
    final revision = _paneRevision;
    bool current() =>
        mounted &&
        identical(c, owner) &&
        c.taskId == id &&
        revision == _paneRevision &&
        _paneInteractive;
    setState(() => _resuming = true);
    try {
      final wanted = owner.historyCwd;
      final actual = await owner.prepareHistoryResume();
      if (!mounted || !current()) return;
      if (wanted.isEmpty || actual.cwd != wanted || !actual.canRunCommand) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t('Working directory was not restored', '未能恢复历史目录')),
            content: Text(
              '${t('Requested: ', '历史目录：')}${wanted.isEmpty ? t('Unknown', '未知') : wanted}\n${t('Current directory: ', '当前停留目录：')}${actual.cwd.isEmpty ? t('Unknown', '无法确认') : actual.cwd}\n${t('Continue here?', '是否在当前目录继续恢复任务？')}',
            ),
            actions: [
              AppActionButton(
                tone: AppActionTone.secondary,
                onPressed: () => Navigator.pop(context, false),
                label: t('Cancel', '取消'),
              ),
              FilledButton(
                onPressed: actual.canRunCommand && actual.cwd.isNotEmpty
                    ? () => Navigator.pop(context, true)
                    : null,
                child: Text(t('Continue here', '在此目录继续')),
              ),
            ],
          ),
        );
        if (confirmed != true || !current()) return;
      }
      await owner.resumeHistory(actual.guard);
    } on Object {
      if (mounted && current()) {
        AppNotifications.message(
          context,
          t(
            'Could not verify the terminal directory. Task remains archived; reconnect and try again.',
            '无法确认终端当前目录，任务尚未恢复。请重连后再试。',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _resuming = false);
    }
  }

  String get _resumeLabel => c.hasDeferredSupplement
      ? t('Send saved requirements', '发送已暂存要求')
      : c.targetChanged
      ? t('Continue on current target', '在当前目标继续')
      : t('Continue task', '继续任务');

  Future<void> _resume({AiTerminalContext? selectedTarget}) async {
    if (_resuming || !_paneInteractive || c.followUpEnded) return;
    final controller = c;
    final taskId = controller.taskId;
    final paneRevision = _paneRevision;
    bool canStart() =>
        mounted &&
        _paneInteractive &&
        _paneRevision == paneRevision &&
        c == controller &&
        controller.taskId == taskId;
    setState(() => _resuming = true);
    try {
      if (selectedTarget != null) {
        // The inline choice applies only to the target displayed at the click.
        // resume() refreshes the terminal and checks that guard before asking.
        await controller.resume(
          label: t('Continue on current target', '在当前目标继续'),
          useCurrentTarget: true,
          expectedTargetGuard: selectedTarget.guard,
          canStart: canStart,
        );
        return;
      }
      await controller.refreshContext();
      if (!mounted ||
          !_paneInteractive ||
          c != controller ||
          controller.taskId != taskId ||
          !controller.canResume) {
        return;
      }
      if (!controller.targetChanged) {
        await controller.resume(label: _resumeLabel, canStart: canStart);
        return;
      }
      final target = controller.context!;
      final previous = controller.originalTarget!;
      final shortDialog = MediaQuery.sizeOf(context).height < 360;
      final useCurrent = await showDialog<bool>(
        context: context,
        animationStyle: appDialogAnimation(context),
        builder: (dialogContext) => AlertDialog(
          title: Text(
            t('Choose execution target', '选择执行目标'),
            style: shortDialog ? Theme.of(context).textTheme.titleMedium : null,
          ),
          titlePadding: shortDialog ? const EdgeInsets.all(16) : null,
          contentPadding: shortDialog
              ? const EdgeInsets.symmetric(horizontal: 16)
              : const EdgeInsets.fromLTRB(24, 20, 24, 24),
          actionsPadding: shortDialog ? const EdgeInsets.all(12) : null,
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
          constraints: const BoxConstraints(maxWidth: 560),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AiTargetComparison(original: previous, current: target, zh: zh),
              const SizedBox(height: 16),
              Text(AiTargetChangeNotice.explanation(zh)),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('ai-target-dialog-return'),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                shortDialog
                    ? t('Terminal', '返回终端')
                    : t('Return to terminal', '返回终端检查原目标'),
              ),
            ),
            FilledButton(
              key: const Key('ai-target-dialog-continue'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                shortDialog
                    ? t('Continue here', '在此继续')
                    : t('Continue on current target', '在当前目标继续'),
              ),
            ),
          ],
        ),
      );
      // A dialog opened for one task must never resume a different task.
      if (!mounted ||
          !_paneInteractive ||
          c != controller ||
          controller.taskId != taskId ||
          !controller.canResume) {
        return;
      }
      if (useCurrent == false) {
        (widget.onInspectOriginalTarget ?? widget.onClose)();
      } else if (useCurrent == true) {
        await controller.resume(
          label: t('Continue on current target', '在当前目标继续'),
          useCurrentTarget: true,
          expectedTargetGuard: target.guard,
          canStart: canStart,
        );
      }
    } finally {
      if (mounted) setState(() => _resuming = false);
    }
  }

  void _returnToReading() {
    _follow = false;
    if (_scroll.hasClients && _returnOffset != null) {
      unawaited(_restorePosition(_returnAnchor, _returnOffset!));
    }
    setState(() {
      _returnOffset = null;
      _returnAnchor = null;
    });
  }

  Widget _recovery() {
    final taskId = c.taskId;
    final checkTerminal = c.terminalError != null || c.hasUnresolvedSubmission;
    final configure = const {
      'configuration',
      'authentication',
      'connection',
      'timeout',
      'response_format',
    }.contains(c.error);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (c.canEndFollowUp || c.followUpEnded)
            Text(
              c.followUpEnded
                  ? c.hasUnresolvedSubmission
                        ? t(
                            'Follow-up ended. The old operation remains unknown and read-only. A new task will not resend it.',
                            '已结束跟进。旧操作仍为未知并保留只读记录，新任务不会重发原命令。',
                          )
                        : t(
                            'Follow-up ended. The original receipt has been updated; this task stays read-only.',
                            '已结束跟进。原回执已更新，该任务继续保留只读记录。',
                          )
                  : t(
                      'If the original result cannot be recovered, you can end follow-up while keeping its unknown record. This does not stop or resend the command.',
                      '如果无法找回原结果，可以结束跟进并保留未知记录。这不会中断或重发原命令。',
                    ),
            ),
          if (c.terminalError != null)
            Text(
              aiErrorText(c.terminalError!, zh),
              key: const Key('ai-terminal-error'),
            ),
          if (c.error != null || c.hasUnresolvedSubmission)
            Text(
              aiErrorText(c.error ?? 'submission_unknown', zh),
              key: const Key('ai-error'),
            ),
          Wrap(
            spacing: 8,
            children: [
              if (c.error == 'quota_exceeded' && c.settings.usesGateway)
                TextButton(
                  onPressed: _openUsage,
                  child: Text(t('View quota and usage', '查看额度与用量')),
                ),
              if (c.canEndFollowUp)
                TextButton(
                  key: const Key('ai-end-follow-up'),
                  onPressed: !_paneInteractive
                      ? null
                      : () {
                          if (c.taskId == taskId && _paneInteractive) {
                            c.endFollowUp();
                          }
                        },
                  child: Text(t('End follow-up', '结束跟进')),
                ),
              if (c.followUpEnded)
                FilledButton.icon(
                  key: const Key('ai-new-independent-task'),
                  onPressed: !_paneInteractive
                      ? null
                      : () {
                          if (c.taskId != taskId || !_paneInteractive) return;
                          _savePosition();
                          c.newTask();
                        },
                  icon: const Icon(Icons.add),
                  label: Text(t('Start a new task', '新建独立任务')),
                ),
              if (checkTerminal)
                TextButton.icon(
                  key: const Key('ai-check-terminal'),
                  onPressed: c.checkingTerminal ? null : c.refreshContext,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(
                    c.checkingTerminal
                        ? t('Checking…', '正在检查…')
                        : c.hasUnresolvedSubmission
                        ? t('Check original submission', '检查原提交')
                        : t('Check terminal status', '检查终端状态'),
                  ),
                ),
              if (c.terminalError != null && widget.onReconnect != null)
                FilledButton.icon(
                  key: const Key('ai-reconnect-terminal'),
                  onPressed: _reconnecting || c.checkingTerminal
                      ? null
                      : () async {
                          setState(() => _reconnecting = true);
                          try {
                            await widget.onReconnect!();
                          } finally {
                            if (mounted) setState(() => _reconnecting = false);
                          }
                        },
                  icon: const Icon(Icons.sync, size: 18),
                  label: Text(
                    _reconnecting
                        ? t('Reconnecting…', '正在重新连接…')
                        : t('Reconnect and inspect', '重新连接并检查'),
                  ),
                ),
              if (checkTerminal)
                TextButton(
                  key: const Key('ai-inspect-terminal'),
                  onPressed: _observeTerminal,
                  child: Text(
                    _journal
                        ? t('Open terminal', '打开终端')
                        : t('Inspect terminal (read-only)', '只读检查终端'),
                  ),
                ),
              if (c.terminalError != null && widget.onConfigureTerminal != null)
                TextButton.icon(
                  key: const Key('ai-terminal-settings'),
                  onPressed: _reconnecting || c.checkingTerminal
                      ? null
                      : widget.onConfigureTerminal,
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: Text(t('SSH connection settings', 'SSH 连接设置')),
                ),
              if (configure)
                TextButton.icon(
                  key: const Key('ai-recovery-settings'),
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: Text(t('AI connection', 'AI 连接')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showLatest() {
    ++_positionRevision;
    _restoringPosition = false;
    _scroll.cancelReadingRestoration();
    if (_scroll.hasClients && _scroll.position.extentAfter > 48) {
      setState(() {
        _returnOffset = _scroll.offset;
        _returnAnchor = _scroll.readingAnchor;
      });
    }
    _follow = true;
    _latest();
  }

  Widget _taskActions({bool includeInlineActions = false}) =>
      PopupMenuButton<String>(
        popUpAnimationStyle: appDialogAnimation(context),
        key: const Key('ai-task-actions'),
        tooltip: t('Task actions', '任务操作'),
        icon: Icon(Icons.more_horiz, semanticLabel: t('Task actions', '任务操作')),
        onSelected: (action) {
          if (!_paneInteractive) return;
          if (action == 'new-task') {
            _savePosition();
            c.newTask();
          }
          if (action == 'interrupt') unawaited(c.interruptCommand());
          if (action == 'return') _returnToReading();
          if (action == 'keyboard') _workspaceFocus.requestFocus();
          if (action == 'pause') c.takeOver();
          if (action == 'resume') unawaited(_resume());
          if (action == 'latest') _showLatest();
          if (action == 'review-policy') unawaited(_openSettings());
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'review-policy',
            child: Text(t('Review policy', '审核策略')),
          ),
          if (includeInlineActions)
            PopupMenuItem(
              key: const Key('ai-new-task'),
              value: 'new-task',
              child: Text(t('New task', '新任务')),
            ),
          if (includeInlineActions && (c.busy || c.canApprove))
            PopupMenuItem(
              key: const Key('ai-take-over'),
              value: 'pause',
              child: Text(t('Pause AI; keep command running', '暂停 AI，命令继续运行')),
            ),
          if (includeInlineActions && c.canResume)
            PopupMenuItem(
              key: const Key('ai-resume'),
              enabled: !_resuming,
              value: 'resume',
              child: Text(_resumeLabel),
            ),
          if (includeInlineActions)
            PopupMenuItem(
              key: const Key('ai-show-latest'),
              value: 'latest',
              child: Text(
                c.canApprove
                    ? t('Locate pending proposal', '定位待确认提案')
                    : t('Show latest', '查看最新'),
              ),
            ),
          if (_mobile && View.of(context).viewInsets.bottom > 0)
            PopupMenuItem(
              key: const Key('ai-hide-keyboard'),
              value: 'keyboard',
              child: Text(t('Hide keyboard', '收起键盘')),
            ),
          if (c.canInterrupt)
            PopupMenuItem(
              value: 'interrupt',
              child: Text(
                t(
                  'Interrupt ${c.context?.runningCommand}',
                  '中断 ${c.context?.runningCommand}',
                ),
              ),
            ),
          if (_returnOffset != null)
            PopupMenuItem(
              value: 'return',
              child: Text(t('Return to reading position', '返回阅读位置')),
            ),
        ],
      );

  Widget _navigationAction({
    required Key key,
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required bool showLabel,
  }) => showLabel
      ? TextButton.icon(
          key: key,
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        )
      : IconButton(
          key: key,
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon, semanticLabel: label),
        );

  bool get _inlineActivity => !_mobile && c.busy && !widget.fullScreenTerminal;

  Widget _activity() => TerminalAiMessageFrame(
    entryId: 'activity',
    isUser: false,
    child: Semantics(
      container: true,
      liveRegion: true,
      label: _announcedStatus,
      excludeSemantics: true,
      child: Row(
        key: const Key('ai-inline-activity'),
        children: [
          Flexible(
            child: Text(
              _status,
              key: const Key('ai-task-status'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: context.appTheme.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          AiRequestIndicator(controller: c, pulse: true),
        ],
      ),
    ),
  );

  Widget _historyNotice() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        const Icon(Icons.info_outline, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(switch (c.historyError) {
            'history_invalid' => t(
              'Some history could not be restored. Original files are preserved.',
              '部分历史记录无法恢复，原文件已保留。',
            ),
            'history_load_failed' => t(
              'History could not be loaded. Current conversations still work.',
              '历史记录读取失败，当前对话仍可使用。',
            ),
            _ => t(
              'Recent changes could not be saved. Keep this window open and retry.',
              '最近的内容尚未保存，请保留此窗口并重试。',
            ),
          }, style: Theme.of(context).textTheme.bodySmall),
        ),
        TextButton(onPressed: c.retryHistory, child: Text(t('Retry', '重试'))),
      ],
    ),
  );

  Widget _statusBar(bool compact, {bool collapsed = false}) => collapsed
      ? _taskActions(includeInlineActions: true)
      : LayoutBuilder(
          builder: (context, bounds) {
            final latestLabel = c.canApprove
                ? t('Locate pending proposal', '定位待确认提案')
                : t('Show latest', '查看最新');
            final returnLabel = t('Return to reading position', '返回阅读位置');
            final textScaler = MediaQuery.textScalerOf(context);
            double labelWidth(String label) {
              final painter = TextPainter(
                text: TextSpan(
                  text: label,
                  style:
                      Theme.of(
                        context,
                      ).textButtonTheme.style?.textStyle?.resolve({}) ??
                      Theme.of(context).textTheme.labelLarge,
                ),
                textDirection: Directionality.of(context),
                textScaler: textScaler,
                maxLines: 1,
              )..layout();
              final width = painter.width + 64;
              painter.dispose();
              return width;
            }

            final reserved =
                textScaler.scale(160) +
                48 *
                    ((c.busy || c.canApprove ? 1 : 0) +
                        (c.canResume ? 1 : 0) +
                        (c.canInterrupt ? 1 : 0) +
                        (_returnOffset != null ? 1 : 0));
            final labelLatest =
                !compact &&
                bounds.maxWidth >= reserved + labelWidth(latestLabel);
            final labelReturn =
                labelLatest &&
                _returnOffset != null &&
                bounds.maxWidth >=
                    reserved -
                        48 +
                        labelWidth(latestLabel) +
                        labelWidth(returnLabel);
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: _mobile ? 16 : 0),
              child: Row(
                children: [
                  if (_inlineActivity) const Spacer(),
                  if (!_inlineActivity) AiRequestIndicator(controller: c),
                  if (compact && !_inlineActivity) const Spacer(),
                  if (!compact && !_inlineActivity)
                    Expanded(
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        label: _announcedStatus,
                        excludeSemantics: true,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            _status,
                            key: const Key('ai-task-status'),
                            maxLines: 2,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ),
                  if (c.busy || c.canApprove)
                    IconButton(
                      key: const Key('ai-take-over'),
                      tooltip: t(
                        'Pause AI; keep command running',
                        '暂停 AI，命令继续运行',
                      ),
                      onPressed: c.takeOver,
                      icon: Icon(
                        Icons.pause_circle_outline,
                        semanticLabel: t(
                          'Pause AI; keep command running',
                          '暂停 AI，命令继续运行',
                        ),
                      ),
                    ),
                  if (c.canResume)
                    IconButton(
                      key: const Key('ai-resume'),
                      tooltip: _resumeLabel,
                      onPressed: _resuming ? null : _resume,
                      icon: Icon(
                        Icons.play_arrow_outlined,
                        semanticLabel: _resumeLabel,
                      ),
                    ),
                  if (!compact && c.canInterrupt)
                    IconButton(
                      key: const Key('ai-interrupt-command'),
                      tooltip: t(
                        'Interrupt ${c.context?.runningCommand} · Ctrl+C',
                        '中断 ${c.context?.runningCommand} · Ctrl+C',
                      ),
                      onPressed: c.interruptCommand,
                      icon: Icon(
                        Icons.stop_circle_outlined,
                        semanticLabel: t('Interrupt command', '中断命令'),
                      ),
                    ),
                  if (compact &&
                      (c.canInterrupt ||
                          _returnOffset != null ||
                          (_mobile && View.of(context).viewInsets.bottom > 0)))
                    _taskActions(),
                  if (!compact && _returnOffset != null)
                    _navigationAction(
                      key: const Key('ai-return-reading'),
                      label: returnLabel,
                      onPressed: _returnToReading,
                      icon: Icons.undo,
                      showLabel: labelReturn,
                    ),
                  ValueListenableBuilder<bool>(
                    valueListenable: _following,
                    builder: (_, following, child) =>
                        _journal &&
                            following &&
                            !c.canApprove &&
                            _returnOffset == null
                        ? const SizedBox.shrink()
                        : child!,
                    child: _navigationAction(
                      key: const Key('ai-show-latest'),
                      label: latestLabel,
                      onPressed: _showLatest,
                      icon: Icons.arrow_downward_outlined,
                      showLabel: labelLatest,
                    ),
                  ),
                ],
              ),
            );
          },
        );

  Widget _prompt({int maxLines = 4, String? hintText, bool dense = false}) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final field = _promptContent(
      maxLines: maxLines,
      hintText:
          hintText ??
          (widget.unifiedWorkspace &&
                  c.inputIntentChoice == InputIntentChoice.automatic
              ? t('Ask AI or enter a command…', '向 AI 提问，或输入命令…')
              : !_mobile && c.busy && !_commandIntent
              ? t('Add requirement…', '补充要求…')
              : ios
              ? _mobileDraftHint
              : null),
      dense: dense,
    );
    if (!ios) return field;
    return IosVoiceInput(
      key: ValueKey((c.taskId, c.context?.sessionId)),
      controller: _input,
      focusNode: _focus,
      enabled:
          _paneInteractive && !c.followUpEnded && !_humanCommandOwnsTerminal,
      chinese: zh,
      child: field,
    );
  }

  Widget _promptContent({
    int maxLines = 4,
    String? hintText,
    bool dense = false,
  }) => Focus(
    onKeyEvent: (_, event) {
      if (!_input.value.composing.isCollapsed) {
        // Native IME owns the text. Do not let Flutter Tab traversal dismiss
        // composition or turn Enter into a command while candidates are open.
        return event.logicalKey == LogicalKeyboardKey.tab ||
                event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      final commandResult = _commandKey(event);
      if (commandResult != KeyEventResult.ignored) return commandResult;
      final keyboard = HardwareKeyboard.instance;
      final shortcut = Theme.of(context).platform == TargetPlatform.macOS
          ? keyboard.isMetaPressed
          : keyboard.isControlPressed;
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.keyI &&
          shortcut) {
        if (_paneInteractive &&
            !c.followUpEnded &&
            !c.busy &&
            c.pending == null &&
            c.attachments.isEmpty &&
            !widget.fullScreenTerminal) {
          _chooseInputIntent(
            _commandIntent ? InputIntentChoice.ai : InputIntentChoice.command,
          );
        }
        return KeyEventResult.handled;
      }
      if ((event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
          !keyboard.isShiftPressed &&
          !keyboard.isAltPressed &&
          !keyboard.isControlPressed &&
          !keyboard.isMetaPressed) {
        if (event is KeyDownEvent) unawaited(_submit());
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: _commandEditor != null
        ? _commandPrompt(maxLines: maxLines, hintText: hintText, dense: dense)
        : TextField(
            key: const Key('ai-prompt'),
            textAlignVertical: TextAlignVertical.center,
            readOnly: c.followUpEnded || !_paneInteractive,
            controller: _input,
            focusNode: _focus,
            minLines: 1,
            maxLines: maxLines,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onEditingComplete: () {},
            style: Theme.of(context).textTheme.bodyLarge,
            strutStyle: StrutStyle.fromTextStyle(
              Theme.of(context).textTheme.bodyLarge!,
              forceStrutHeight: true,
            ),
            decoration: InputDecoration(
              filled: false,
              hoverColor: Colors.transparent,
              prefixIcon:
                  _useCompactMobile &&
                      !_focus.hasFocus &&
                      _input.text.isEmpty &&
                      Theme.of(context).platform == TargetPlatform.iOS &&
                      !c.followUpEnded &&
                      !c.hasUnresolvedSubmission &&
                      c.terminalError == null &&
                      !c.targetChanged
                  ? Icon(
                      Icons.mic_none_rounded,
                      size: 16,
                      color: context.appTheme.textSubtle,
                    )
                  : null,
              prefixIconConstraints: const BoxConstraints(
                minWidth: 22,
                minHeight: 20,
              ),
              hintText:
                  hintText ??
                  (widget.unifiedWorkspace
                      ? (_commandIntent
                            ? t('Enter a command…', '输入命令…')
                            : t('Ask AI…', '向 AI 提问…'))
                      : t('Ask about this terminal…', '向当前终端提问…')),
              // Retain the standard tap row; symmetric compact padding keeps the
              // text centered rather than adding empty space below a dense field.
              isDense: dense ? false : null,
              hintMaxLines: dense ? 1 : null,
              contentPadding: dense
                  ? const EdgeInsets.symmetric(vertical: 8)
                  : _journal
                  ? const EdgeInsets.symmetric(vertical: 8)
                  : null,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
  );

  void _insertDiagnosis(AiBlockContext block) {
    if (c.followUpEnded || !_paneInteractive) return;
    if (_input.text.trim().isEmpty || !c.attachments.contains(block)) return;
    final value = _input.value;
    final offset = value.selection.isValid
        ? value.selection.extentOffset
        : value.text.length;
    final question = t(
      'Explain why this command failed and propose a corrected command: ${block.command}',
      '请解释这条命令失败的原因，并提出修正建议：${block.command}',
    );
    final insert =
        '${offset > 0 && value.text[offset - 1] != "\n" ? "\n" : ""}$question';
    _input.value = TextEditingValue(
      text: value.text.replaceRange(offset, offset, insert),
      selection: TextSelection.collapsed(offset: offset + insert.length),
    );
    _chooseInputIntent(InputIntentChoice.ai);
  }

  Widget _pendingContexts({bool compact = false}) => TextButton.icon(
    key: const Key('ai-pending-contexts'),
    style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
    onPressed: () => showDialog<void>(
      context: context,
      animationStyle: appDialogAnimation(context),
      builder: (dialogContext) => AlertDialog(
        title: Text(t('Pending context', '待附加上下文')),
        content: ListenableBuilder(
          listenable: c,
          builder: (_, _) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < c.attachments.length; i++) ...[
                  _contextChip(c.attachments[i], removable: true),
                  if (!c.followUpEnded &&
                      _input.text.trim().isNotEmpty &&
                      c.attachments[i].exitCode != null &&
                      c.attachments[i].exitCode != 0)
                    TextButton.icon(
                      key: ValueKey(
                        'ai-insert-diagnosis-${c.attachments[i].id}',
                      ),
                      onPressed: () {
                        _insertDiagnosis(c.attachments[i]);
                        Navigator.pop(dialogContext);
                      },
                      icon: const Icon(Icons.add_comment_outlined),
                      label: Text(t('Insert diagnosis question', '插入诊断问题')),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Close', '关闭')),
          ),
        ],
      ),
    ),
    icon: const Icon(Icons.attach_file, size: 18),
    label: Text(
      compact
          ? '${c.attachments.length}'
          : t(
              '${c.attachments.length} ${c.attachments.length == 1 ? 'source' : 'sources'}',
              '${c.attachments.length} 个来源',
            ),
    ),
  );

  final GlobalKey _intentMenuKey = GlobalKey();

  Widget _inputIntentMenu({bool condensed = false}) {
    final command = _commandIntent;
    final label =
        '${c.inputIntentChoice == InputIntentChoice.automatic ? t('Auto · ', '自动 · ') : ''}${command ? t('Command', '命令') : 'AI'}';
    if (_useCompactMobile) {
      return ComposerIntentMenu(
        key: _intentMenuKey,
        buttonKey: const Key('ai-input-intent'),
        choice: c.inputIntentChoice,
        command: command,
        chinese: zh,
        enabled: _paneInteractive && !c.followUpEnded,
        commandEnabled:
            !c.busy &&
            c.pending == null &&
            c.attachments.isEmpty &&
            !widget.fullScreenTerminal,
        commandLabel: c.attachments.isEmpty
            ? null
            : t('Command · remove sources first', '命令 · 请先移除来源'),
        onSelected: (choice) {
          if (!_paneInteractive || c.followUpEnded) return;
          _chooseInputIntent(choice);
          _focus.requestFocus();
        },
      );
    }
    Widget optionLabel(String text, InputIntentChoice choice) => Row(
      children: [
        Expanded(child: Text(text)),
        if (c.inputIntentChoice == choice)
          Icon(Icons.check, size: 18, semanticLabel: t('Current', '当前')),
      ],
    );
    return PopupMenuButton<InputIntentChoice>(
      key: const Key('ai-input-intent'),
      enabled: _paneInteractive && !c.followUpEnded,
      popUpAnimationStyle: appDialogAnimation(context),
      tooltip: t('Input intent', '输入意图'),
      onSelected: (choice) {
        if (!_paneInteractive || c.followUpEnded) return;
        _chooseInputIntent(choice);
        _focus.requestFocus();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: InputIntentChoice.automatic,
          child: optionLabel(
            t('Automatic', '自动识别'),
            InputIntentChoice.automatic,
          ),
        ),
        PopupMenuItem(
          value: InputIntentChoice.command,
          enabled:
              !c.busy &&
              c.pending == null &&
              c.attachments.isEmpty &&
              !widget.fullScreenTerminal,
          child: optionLabel(
            c.attachments.isEmpty
                ? t('Command', '命令')
                : t('Command · remove sources first', '命令 · 请先移除来源'),
            InputIntentChoice.command,
          ),
        ),
        PopupMenuItem(
          value: InputIntentChoice.ai,
          child: optionLabel('AI', InputIntentChoice.ai),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: _useCompactMobile && condensed
                ? const EdgeInsets.symmetric(horizontal: 2, vertical: 8)
                : EdgeInsets.zero,
            decoration: _useCompactMobile && condensed
                ? BoxDecoration(
                    color: context.appTheme.chrome,
                    borderRadius: BorderRadius.circular(8),
                  )
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: condensed
                        ? Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: _useCompactMobile ? 12 : null,
                            height: _useCompactMobile ? 1.25 : null,
                            letterSpacing: _useCompactMobile ? 0 : null,
                          )
                        : Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  size: _useCompactMobile && condensed ? 14 : 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _expandDraftButton() => IconButton(
    key: const Key('ai-expand-draft'),
    tooltip: t('Expand editor', '展开编辑'),
    onPressed: c.followUpEnded || !_paneInteractive ? null : _expandDraft,
    constraints: BoxConstraints.tightFor(
      width: _journal ? 32 : 44,
      height: _journal ? 32 : 44,
    ),
    icon: Icon(
      Icons.open_in_full_outlined,
      size: _journal
          ? 16
          : _useCompactMobile
          ? 18
          : 20,
      semanticLabel: t('Expand editor', '展开编辑'),
    ),
  );

  Widget _hideKeyboardButton() => IconButton(
    key: const Key('ai-dismiss-keyboard'),
    tooltip: t('Hide keyboard', '收起键盘'),
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    onPressed: () {
      _focus.unfocus();
      _workspaceFocus.requestFocus();
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
    },
    icon: const Icon(Icons.keyboard_hide_outlined),
  );

  Widget _sendButton({bool iconOnly = false}) {
    final command = _commandIntent;
    final accepting = _hasCommandCandidate;
    final canSend =
        _paneInteractive &&
        !c.followUpEnded &&
        (accepting || _input.text.trim().isNotEmpty) &&
        (!c.hasUnresolvedSubmission || !command) &&
        _input.value.composing.isCollapsed &&
        (!command || c.canRunUserCommand) &&
        (!_useCompactMobile || _mobileCanSubmit);
    final label = accepting
        ? t('Accept', '采用')
        : c.hasUnresolvedSubmission && !command
        ? t('Save requirement', '暂存要求')
        : command
        ? t('Run', '执行')
        : c.busy || c.canApprove
        ? t('Add requirement', '补充要求')
        : _journal
        ? t('Send', '发送')
        : t('Send to AI', '发送给 AI');
    return Tooltip(
      message: label,
      child: FilledButton(
        key: const Key('ai-send'),
        focusNode: _sendFocus,
        onPressed: canSend ? _submit : null,
        style: _useCompactMobile && iconOnly
            ? FilledButton.styleFrom(
                fixedSize: const Size.square(34),
                minimumSize: const Size.square(34),
                maximumSize: const Size.square(34),
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
                tapTargetSize: MaterialTapTargetSize.padded,
                visualDensity: VisualDensity.standard,
              )
            : FilledButton.styleFrom(
                minimumSize: Size(44, _journal ? 32 : 44),
                disabledBackgroundColor: context.appTheme.disabledActionFill,
                disabledForegroundColor:
                    context.appTheme.disabledActionForeground,
                side: _journal
                    ? BorderSide(color: context.appTheme.borderStrong)
                    : null,
                shape: _journal
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      )
                    : null,
                padding: EdgeInsets.symmetric(
                  horizontal: iconOnly ? 10 : 12,
                  vertical: 8,
                ),
              ),
        child: iconOnly
            ? Icon(
                command
                    ? Icons.keyboard_return
                    : _useCompactMobile && c.hasUnresolvedSubmission
                    ? Icons.save_outlined
                    : Icons.arrow_upward,
                size: _useCompactMobile ? 18 : null,
                semanticLabel: label,
              )
            : _journal
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.arrow_upward_outlined, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              )
            : Text(label),
      ),
    );
  }

  void _promptFocusChanged() {
    if (mounted && _journal) setState(() {});
  }

  Widget _attachContextMenu() => PopupMenuButton<AiBlockContext>(
    key: const Key('ai-attach-context'),
    tooltip: t('Attach terminal output', '附加终端输出'),
    enabled: _paneInteractive && !c.followUpEnded,
    icon: Icon(
      AppIcons.add,
      size: 18,
      semanticLabel: t('Attach terminal output', '附加终端输出'),
    ),
    onSelected: (block) {
      if (!_paneInteractive || c.followUpEnded) return;
      c.attachContext(block);
      _chooseInputIntent(InputIntentChoice.ai);
      _focus.requestFocus();
    },
    itemBuilder: (_) {
      final source = c.context;
      final block = source?.lastBlock;
      return [
        if (block != null)
          PopupMenuItem(
            value: block.withFallbackSource(source!),
            child: Text(t('Attach latest command output', '附加最近命令输出')),
          )
        else
          PopupMenuItem(
            enabled: false,
            child: Text(t('No command output yet', '暂无可附加的命令输出')),
          ),
      ];
    },
  );

  Widget _composerModelMenu() => AiComposerModelMenu(
    settings: c.settings,
    catalog: widget.modelCatalog,
    enabled:
        _paneInteractive && !c.busy && c.pending == null && !c.followUpEnded,
    canSelect: () =>
        mounted &&
        widget.active &&
        (widget.canInteract?.call() ?? true) &&
        !c.busy &&
        c.pending == null &&
        !c.followUpEnded,
    onConfigure: _openSettings,
    onSelect: (model, expected) async {
      final draft = c.draft;
      final changed = await c.settings.selectModel(model, expected: expected);
      // ACP configuration changes may start a new agent task;
      // keep the user's unsubmitted draft in that task.
      if (changed && mounted && c.draft != draft) {
        c.setDraft(draft);
      }
      return changed;
    },
  );

  Widget _composer(
    bool compact, {
    bool short = false,
    bool singleRow = false,
    bool tiny = false,
    int maxLines = 4,
  }) {
    if (c.restoredHistory) return _historyResumeButton();
    final palette = context.appTheme;
    if (tiny) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: _prompt(maxLines: 1)),
                _expandDraftButton(),
                _hideKeyboardButton(),
                _sendButton(iconOnly: true),
              ],
            ),
            Row(
              children: [
                if (c.attachments.isNotEmpty) _pendingContexts(compact: true),
                Expanded(child: _inputIntentMenu()),
                Tooltip(
                  message: _status,
                  child: Semantics(
                    liveRegion: true,
                    label: _announcedStatus,
                    child: _taskActions(includeInlineActions: true),
                  ),
                ),
                IconButton(
                  key: const Key('ai-close'),
                  tooltip: t('Collapse to read-only terminal', '收起并只读查看终端'),
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  onPressed: _collapseTask,
                  icon: const Icon(Icons.close, size: 20),
                ),
                if (widget.onObserveTerminal != null)
                  IconButton(
                    key: const Key('ai-observe-terminal'),
                    tooltip: t('View terminal (read-only)', '只读查看终端'),
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                    onPressed: _observeTerminal,
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                  ),
              ],
            ),
          ],
        ),
      );
    }
    return Padding(
      key: const Key('ai-command-surface'),
      padding: EdgeInsets.symmetric(
        horizontal: _mobile
            ? (singleRow
                  ? 4
                  : compact
                  ? 6
                  : 12)
            : 0,
        vertical: singleRow
            ? 4
            : compact
            ? 6
            : 12,
      ),
      child: AppPromptSurface(
        maxWidth: _journal
            ? double.infinity
            : ChatTheme.of(context).contentMaxWidth,
        quiet: _journal,
        focused: _focus.hasFocus,
        padding: EdgeInsets.symmetric(
          horizontal: singleRow
              ? 6
              : compact
              ? 8
              : 14,
          vertical: singleRow ? 0 : 6,
        ),
        header: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!short)
              LayoutBuilder(
                builder: (context, bounds) {
                  final target = Row(
                    children: [
                      if (_journal) ...[
                        Icon(
                          AppIcons.terminal,
                          size: 16,
                          color: palette.textMuted,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Tooltip(
                          message:
                              '${widget.targetLabel} · ${c.context?.cwd ?? ''}',
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: widget.targetLabel.isEmpty
                                      ? t('Current terminal', '当前终端')
                                      : widget.targetLabel,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                TextSpan(text: ' · ${c.context?.cwd ?? ''}'),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: palette.textMuted),
                          ),
                        ),
                      ),
                    ],
                  );
                  final review = TextButton.icon(
                    key: const Key('ai-composer-review-policy'),
                    onPressed: _openSettings,
                    style: TextButton.styleFrom(
                      foregroundColor: palette.textMuted,
                    ),
                    icon: const Icon(AppIcons.security, size: 16),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            c.settings.configuration?.approvalMode ==
                                    AiApprovalMode.smart
                                ? t('Smart review', '智能审核')
                                : t('Confirm each', '每次确认'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                  final controls = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: review),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: _composerModelMenu(),
                        ),
                      ),
                    ],
                  );
                  final targetRow = Row(
                    children: [
                      Expanded(child: target),
                      if (c.attachments.isNotEmpty) _pendingContexts(),
                    ],
                  );
                  if (!_journal) return targetRow;
                  if (bounds.maxWidth < 620 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        targetRow,
                        Align(
                          alignment: Alignment.centerRight,
                          child: controls,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: targetRow),
                      const SizedBox(width: 8),
                      controls,
                    ],
                  );
                },
              ),
            if (c.attachments.isNotEmpty && !short)
              LayoutBuilder(
                builder: (context, bounds) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < c.attachments.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: bounds.maxWidth,
                            ),
                            child: _contextChip(
                              c.attachments[i],
                              removable: true,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        editor: singleRow
            ? const SizedBox.shrink()
            : Padding(
                padding: EdgeInsets.symmetric(
                  vertical: _mobile || short ? 0 : 6,
                ),
                child: _prompt(maxLines: maxLines),
              ),
        actions: LayoutBuilder(
          builder: (context, bounds) => Row(
            children: [
              if (singleRow) ...[
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: bounds.maxWidth * .3),
                  child: _inputIntentMenu(),
                ),
                const SizedBox(width: 4),
                Expanded(child: _prompt(maxLines: 1)),
              ] else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_journal) _attachContextMenu(),
                        Flexible(child: _inputIntentMenu()),
                        if (short) Flexible(child: _composerModelMenu()),
                      ],
                    ),
                  ),
                ),
              if (_commandEditor != null) _commandActions(),
              _expandDraftButton(),
              if (!_mobile && !singleRow) const SizedBox(width: 8),
              if (singleRow)
                _sendButton(iconOnly: bounds.maxWidth < 480)
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: bounds.maxWidth * .55),
                  child: _sendButton(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _readingColumn(Widget child) => LayoutBuilder(
    builder: (context, bounds) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: _mobile || widget.fullScreenTerminal
            ? 0
            : bounds.maxWidth < 600
            ? 12
            : _journal
            ? 40
            : 24,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _mobile || widget.fullScreenTerminal
                ? double.infinity
                : _readingWidth,
          ),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      _reportOutputWidth(bounds.maxWidth);
      final compact = bounds.maxHeight <= 360 || bounds.maxWidth < 600;
      // Phone landscape keyboards can leave barely two control rows. Keep the
      // draft and primary action on one row without resizing the underlying PTY.
      // Reserve enough reading space for one full-sized timeline action too.
      // A three-row composer can otherwise consume a short 260-point window.
      final singleRow = _mobile && bounds.maxHeight < 320;
      final tiny = _mobile && bounds.maxHeight < 100;
      final short =
          bounds.maxHeight <=
          360 * (_mobile ? 1 : MediaQuery.textScalerOf(context).scale(1));
      final narrow = _mobile || bounds.maxWidth < 600;
      final composer = _composer(
        compact,
        short: short,
        singleRow: singleRow,
        tiny: tiny,
        maxLines: bounds.maxHeight < 280 ? 1 : (_mobile ? 5 : 4),
      );
      final items = <CommandBlockTimelineItem>[];
      final renderedBlocks = <String>{};
      void addSource(AiBlockContext source) {
        final id = source.id;
        if (widget.timelineBuilder == null ||
            id == null ||
            (source.sourceSessionId != null &&
                source.sourceSessionId != c.context?.sessionId &&
                !c.retainsSource(source.sourceSessionId!))) {
          return;
        }
        if (renderedBlocks.add('${source.sourceSessionId}:$id')) {
          items.add(
            CommandBlockTimelineItem.block(
              id,
              id: 'source-${source.sourceSessionId}-$id',
              sourceSessionId: source.sourceSessionId,
            ),
          );
        }
      }

      for (final entry in c.transcript) {
        for (final source in entry.contexts) {
          addSource(source);
        }
        if (entry.state == AiEntryState.accepted &&
            entry.blockId != null &&
            widget.timelineBuilder != null) {
          if (entry.approvalReview case final review?) {
            items.add(
              CommandBlockTimelineItem.content(
                'approval-${entry.id}',
                (_) => _journal
                    ? TerminalAiJournalRow(
                        itemId: 'approval-${entry.id}',
                        icon: Icons.check_circle_outline,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                          child: AiApprovalNotice(
                            review: review,
                            confirmed: true,
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                        child: AiApprovalNotice(
                          review: review,
                          confirmed: true,
                        ),
                      ),
              ),
            );
          }
          if (renderedBlocks.add(
            '${entry.target?.sessionId}:${entry.blockId}',
          )) {
            items.add(
              CommandBlockTimelineItem.block(
                entry.blockId,
                id: entry.id,
                sourceSessionId: entry.target?.sessionId,
              ),
            );
          }
        } else {
          items.add(
            CommandBlockTimelineItem.content(
              entry.id,
              (_) => _entry(entry, narrow),
            ),
          );
        }
      }
      for (final source in c.attachments) {
        addSource(source);
      }
      if (_inlineActivity) {
        items.add(
          CommandBlockTimelineItem.content(
            'ai-activity-${c.taskId}',
            (_) => _activity(),
          ),
        );
      }
      final empty =
          c.transcript.isEmpty &&
          c.attachments.isEmpty &&
          !_inlineActivity &&
          (widget.commandSession?.blocks.blocks.isEmpty ?? true);
      if (empty && _useCompactMobile) {
        items.add(
          CommandBlockTimelineItem.content('empty', (_) => _emptyState()),
        );
      }
      if (c.targetChanged && c.terminalError == null) {
        final target = c.context!;
        final original = c.originalTarget!;
        items.add(
          CommandBlockTimelineItem.content(
            'target-changed',
            (_) => AiTargetChangeNotice(
              original: original,
              current: target,
              zh: zh,
              unresolvedSubmission: c.hasUnresolvedSubmission,
              onReturn: widget.onInspectOriginalTarget ?? widget.onClose,
              onContinue: c.canResume && !_resuming
                  ? () => _resume(selectedTarget: target)
                  : null,
            ),
          ),
        );
      }
      final targetNoticeExplainsError =
          c.targetChanged &&
          (c.error == 'stale_context' || c.error == 'target_changed');
      // Mobile exposes recovery once in the pinned task strip/details sheet.
      // Original proposals and source/target notices stay in the transcript.
      if (!_useCompactMobile &&
          ((c.error != null && !targetNoticeExplainsError) ||
              c.terminalError != null ||
              c.hasUnresolvedSubmission ||
              c.followUpEnded)) {
        items.add(
          CommandBlockTimelineItem.content('error', (_) => _recovery()),
        );
      }
      final rawTimeline =
          widget.timelineBuilder?.call(items, _scroll, _following) ??
          CommandTimelineView(
            controller: _scroll,
            followTail: () => _follow,
            itemIds: [for (final item in items) item.id],
            itemBuilder: (context, index) =>
                items[index].builder?.call(context) ?? const SizedBox.shrink(),
          );
      final timeline = _journal
          ? TerminalAiJournal(
              lastItemId: items.lastOrNull?.id,
              child: rawTimeline,
            )
          : context.usesAppleGroups
          ? Theme(
              data: Theme.of(context).copyWith(
                extensions: [
                  ...Theme.of(
                    context,
                  ).extensions.values.where((value) => value is! ComposerTheme),
                  ComposerTheme.of(
                    context,
                  ).copyWith(surface: context.groupedBackground),
                ],
              ),
              child: rawTimeline,
            )
          : rawTimeline;
      final workspace = Material(
        key: const Key('terminal-ai-workspace'),
        color: context.usesAppleGroups
            ? context.groupedBackground
            : _journal
            ? context.appTheme.panel
            : context.appTheme.canvas,
        child: ExcludeFocus(
          excluding: !widget.active,
          child: IgnorePointer(
            ignoring: !widget.active,
            child: Focus(
              focusNode: _workspaceFocus,
              autofocus: widget.active,
              onKeyEvent: (_, event) {
                if (!widget.active) return KeyEventResult.ignored;
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape &&
                    (!_input.value.composing.isValid ||
                        _input.value.composing.isCollapsed)) {
                  if (_desktopReview != null) {
                    _closeDesktopReview();
                  } else {
                    _observeTerminal();
                  }
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: _reviewPresentation(
                _useCompactMobile
                    ? _mobilePage(timeline, bounds)
                    : tiny
                    ? SingleChildScrollView(
                        key: const Key('ai-short-window-scroll'),
                        child: _composer(
                          true,
                          short: true,
                          singleRow: true,
                          tiny: true,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!tiny) _header(compact, singleRow: singleRow),
                          Divider(
                            height: 1,
                            color: _journal
                                ? context.appTheme.border
                                : context.appTheme.borderStrong,
                          ),
                          Expanded(
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (notification) {
                                if (notification.depth == 0 &&
                                    (notification is ScrollStartNotification &&
                                            notification.dragDetails != null ||
                                        notification
                                                is UserScrollNotification &&
                                            notification.direction !=
                                                ScrollDirection.idle)) {
                                  _follow = false;
                                  _replyFocusAllowed = false;
                                  _positionRevision++;
                                  _restoringPosition = false;
                                }
                                return false;
                              },
                              child: Listener(
                                onPointerDown: (_) =>
                                    _replyFocusAllowed = false,
                                child: KeyedSubtree(
                                  key: ValueKey(_taskId),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _readingColumn(timeline),
                                      if (empty && !_useCompactMobile)
                                        Align(
                                          alignment: Alignment.bottomCenter,
                                          child: _readingColumn(_emptyState()),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (c.historyError != null)
                            _readingColumn(_historyNotice()),
                          if (!compact) _readingColumn(_statusBar(false)),
                          if (compact &&
                              !short &&
                              !singleRow &&
                              !c.restoredHistory)
                            _readingColumn(
                              Row(
                                children: [
                                  if (short && c.attachments.isNotEmpty)
                                    _pendingContexts(),
                                  if (View.of(context).viewInsets.bottom > 0)
                                    _hideKeyboardButton(),
                                  Expanded(
                                    child: Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: _statusBar(true),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (!_mobile && short)
                            // At large desktop text sizes keep reading space;
                            // the composer retains all controls in its scroll.
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: bounds.maxHeight * .5,
                              ),
                              child: SingleChildScrollView(
                                child: _readingColumn(composer),
                              ),
                            )
                          else
                            _readingColumn(composer),
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
      return ChatTheme(
        data: ChatThemeData(
          colors: ChatTheme.of(context).colors,
          bodyFontSize: ChatTheme.of(context).bodyFontSize,
          contentMaxWidth: _readingWidth,
        ),
        child: workspace,
      );
    },
  );
}
