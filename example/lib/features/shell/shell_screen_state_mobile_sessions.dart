part of 'shell_screen.dart';

extension _ShellScreenMobileSessions on _ShellScreenState {
  String? _bufferClearUnavailableReason(String sessionId) {
    if (_sessionSourceInUse(sessionId)) {
      return context.l10n.mobileSessionReferencedByAi;
    }
    if (_paneForSession(
          ref.read(sessionControllerProvider),
          sessionId,
        )?.isExited ==
        true) {
      return context.l10n.mobileSessionDisconnectedDetail;
    }
    return null;
  }

  Map<String, String> _liveMobileReconnections(SessionState state) => {
    for (final source in state.reconnectionTargets.keys)
      if (state.liveReconnectionFor(source) case final String target)
        source: target,
  };

  bool _sessionSourceInUse(
    String sessionId, {
    Set<String> closingSessions = const {},
  }) =>
      _terminalReconnects.containsKey(sessionId) ||
      _aiSessions.entries.any(
        (entry) =>
            entry.key != sessionId &&
            !closingSessions.contains(entry.key) &&
            entry.value.retainsSource(sessionId),
      );

  Set<String> _protectedMobileSessionIds(SessionState state) => {
    for (final tab in state.tabs)
      for (final pane in tab.effectivePanes)
        if (_sessionSourceInUse(pane.sessionId)) pane.sessionId,
  };

  Future<String?> _reconnectMobileSession(String sessionId) async {
    final next = await _reconnectTerminalSession(sessionId);
    if (!mounted) return null;
    if (next != null && _sessionExists(next)) {
      _activateSession(ref.read(sessionControllerProvider.notifier), next);
    } else if (_sessionExists(sessionId)) {
      _showShellSnackBar(context.l10n.mobileSessionReconnectFailed);
    }
    return next;
  }

  Future<void> _closeMobileSession(String sessionId) async {
    final state = ref.read(sessionControllerProvider);
    if (_paneForSession(state, sessionId) == null) return;
    await _closeSessionAfterRecordingGate(
      ref.read(sessionControllerProvider.notifier),
      state,
      sessionId,
    );
  }

  Future<void> _clearDisconnectedMobileSessions() async {
    if (_clearingDisconnectedSessions) return;
    _clearingDisconnectedSessions = true;
    try {
      // Newer AI owners are closed before the old output they reference. An
      // owner that is still running is never included in this operation.
      final state = ref.read(sessionControllerProvider);
      final candidates = state.sessionIdsInCloseOrder(
        state.tabs
            .expand((tab) => tab.effectivePanes)
            .where((pane) => pane.isExited)
            .map((pane) => pane.sessionId)
            .toList()
            .reversed,
      );
      for (final id in candidates) {
        if (!mounted) return;
        final pane = _paneForSession(ref.read(sessionControllerProvider), id);
        if (pane?.isExited != true || _sessionSourceInUse(id)) continue;
        await _closeMobileSession(id);
      }
      if (!mounted) return;
      if (ref
          .read(sessionControllerProvider)
          .tabs
          .expand((tab) => tab.effectivePanes)
          .any((pane) => pane.isExited)) {
        _showShellSnackBar(context.l10n.mobileSessionsClearPartial);
      }
    } finally {
      _clearingDisconnectedSessions = false;
    }
  }

  Widget _buildSshConnectionsHome(
    SessionController sessionController,
    AppThemeTokens palette, {
    required bool mobileNavigation,
  }) => Consumer(
    builder: (context, ref, _) {
      final state = ref.watch(sessionControllerProvider);
      return SshOnlyShellEmptyState(
        key: const Key('shell-empty-state'),
        palette: palette,
        profiles: state.profiles,
        sessions: mobileNavigation ? state.tabs : const [],
        activeSessionId: state.activeSessionId,
        liveReconnections: _liveMobileReconnections(state),
        protectedSessionIds: _protectedMobileSessionIds(state),
        onReconnectSession: (id) => unawaited(_reconnectMobileSession(id)),
        onCloseSession: (id) => unawaited(_closeMobileSession(id)),
        onClearDisconnected: () =>
            unawaited(_clearDisconnectedMobileSessions()),
        onResumeSession: (id) => _activateSession(sessionController, id),
        onManageProfiles: () =>
            _openProfilesSheet(sessionController, _sessionState),
        onOpenProfile: (profile) => _createSession(sessionController, profile),
        onCreateProfile: () =>
            unawaited(_openSshProfileCreator(sessionController, _sessionState)),
      );
    },
  );

  void _showMobileConnections() {
    FocusManager.instance.primaryFocus?.unfocus();
    _mutateState(() => _mobileConnectionsOpen = true);
  }

  Future<void> _showMobileSessions(SessionController controller) async {
    if (_mobileSessionsOpen) return;
    _mobileSessionsOpen = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final Object? selected;
    try {
      selected = await showModalBottomSheet<Object>(
        context: context,
        sheetAnimationStyle: appDialogAnimation(context),
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: context.groupedBackground,
        builder: (sheetContext) => Consumer(
          builder: (context, ref, _) {
            final state = ref.watch(sessionControllerProvider);
            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .75,
                ),
                child: ListView(
                  key: const Key('mobile-sessions-sheet'),
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.mobileSessionsTitle,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.dismiss,
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    MobileSessionList(
                      tabs: state.tabs,
                      activeSessionId: state.activeSessionId,
                      liveReconnections: _liveMobileReconnections(state),
                      protectedSessionIds: _protectedMobileSessionIds(state),
                      onSelect: (pane) =>
                          Navigator.pop(sheetContext, pane.sessionId),
                      onReconnect: (pane) => Navigator.pop(sheetContext, (
                        reconnect: pane.sessionId,
                      )),
                      onDisconnect: (pane) =>
                          unawaited(_closeMobileSession(pane.sessionId)),
                      onRemove: (pane) =>
                          unawaited(_closeMobileSession(pane.sessionId)),
                      onClearDisconnected: () =>
                          unawaited(_clearDisconnectedMobileSessions()),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.add_rounded),
                      title: Text(context.l10n.newSshConnection),
                      onTap: () => Navigator.pop(sheetContext, '__new__'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    } finally {
      _mobileSessionsOpen = false;
    }
    if (!mounted || selected == null) return;
    if (selected case (:final String reconnect)) {
      await _reconnectMobileSession(reconnect);
    } else if (selected == '__new__') {
      await _openNewSessionLauncher(
        controller,
        ref.read(sessionControllerProvider),
      );
    } else if (selected is String && _sessionExists(selected)) {
      _activateSession(controller, selected);
    }
  }
}
