part of 'shell_screen.dart';

extension _ShellScreenStateSessions on _ShellScreenState {
  /// Ends the UI-owned controller lifetimes when the complete shell closes.
  /// Individual session removal uses _clearPresentationStateForSession below.
  void _disposePresentationControllers() {
    for (final guard in _selectionResizeGuards.values) {
      guard.dispose();
    }
    _selectionResizeGuards.clear();
    for (final selectionController in _selectionControllers.values) {
      selectionController.dispose();
    }
    for (final entry in _tabColorViewportControllers.entries) {
      final listener = _tabColorViewportListeners[entry.key];
      if (listener != null) {
        entry.value.removeListener(listener);
      }
    }
    _tabColorViewportControllers.clear();
    _tabColorViewportListeners.clear();
    _lastTabColors.clear();
    for (final focusNode in _terminalFocusNodes.values) {
      focusNode.dispose();
    }
    _searchFocusNode.dispose();
    for (final ai in _aiSessions.values) {
      _retireAiHistory(ai);
      ai.dispose();
    }
    _aiSessions.clear();
    for (final session in _composerSessions.values) {
      session.dispose();
    }
    _composerSessions.clear();
    for (final reader in _readerControllers.values) {
      reader.dispose();
    }
    _readerControllers.clear();
  }

  void _commitViewportResize(
    SessionController sessionController,
    String sessionId,
    Size viewportSize,
    double devicePixelRatio,
  ) {
    if (!mounted ||
        sessionController.isShuttingDown ||
        !_sessionExists(sessionId)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_sessionExists(sessionId)) return;
      if (_scheduledViewportSizes[sessionId] != viewportSize ||
          _terminalViewportDevicePixelRatios[sessionId] != devicePixelRatio) {
        return;
      }
      void applyResize() {
        sessionController.resizeSession(
          sessionId,
          viewportSize,
          devicePixelRatio,
        );
        _committedViewportSizes[sessionId] = viewportSize;
        _refreshSearchMatchesAfterResize(sessionId);
      }

      final selection = _selectionControllers[sessionId];
      if (selection == null) {
        applyResize();
      } else {
        _selectionResizeGuards
            .putIfAbsent(sessionId, () => SelectionResizeGuard(selection))
            .resize(applyResize);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _sessionExists(String sessionId) {
    return ref
        .read(sessionControllerProvider)
        .tabs
        .any((tab) => tab.containsSession(sessionId));
  }

  void _scheduleViewportResize(
    SessionController sessionController,
    String sessionId,
    Size viewportSize,
    double devicePixelRatio, {
    required bool immediate,
  }) {
    _scheduledViewportSizes[sessionId] = viewportSize;
    _terminalViewportDevicePixelRatios[sessionId] = devicePixelRatio;
    if (immediate) {
      _viewportResizeTimers.remove(sessionId)?.cancel();
      _commitViewportResize(
        sessionController,
        sessionId,
        viewportSize,
        devicePixelRatio,
      );
      return;
    }

    // Keep the timer's deadline while replacing its target with latest metrics.
    // Continuous window dragging therefore cannot starve native resize.
    if (_viewportResizeTimers.containsKey(sessionId)) return;
    _viewportResizeTimers[sessionId] = Timer(
      _ShellScreenState._viewportResizeInterval,
      () {
        _viewportResizeTimers.remove(sessionId);
        final latestSize = _scheduledViewportSizes[sessionId];
        final latestRatio = _terminalViewportDevicePixelRatios[sessionId];
        if (latestSize == null || latestRatio == null) return;
        _commitViewportResize(
          sessionController,
          sessionId,
          latestSize,
          latestRatio,
        );
      },
    );
  }

  void _clearViewportMetricsForSession(String sessionId) {
    _aiTerminalOutputWidths.remove(sessionId);
    _viewportResizeTimers.remove(sessionId)?.cancel();
    _scheduledViewportSizes.remove(sessionId);
    _committedViewportSizes.remove(sessionId);
    _measuredTerminalCellSizes.remove(sessionId);
    _terminalViewportKeys.removeWhere((key, _) => key.sessionId == sessionId);
    _paneDropTargetKeys.removeWhere((key, _) => key.sessionId == sessionId);
    _terminalViewportDevicePixelRatios.remove(sessionId);
  }

  void _clearPresentationStateForSession(String sessionId) {
    _sshAuthPromptPresenter.cancelSession(sessionId);
    _sshHostKeyPromptPresenter.cancelSession(sessionId);
    _invalidateZmodemPickerRequest(sessionId);
    unawaited(_cancelOsc1337AttentionRequest(sessionId));
    _osc1337FireworksTimers.remove(sessionId)?.cancel();
    _detachTabColorViewportListener(sessionId);
    _clearViewportMetricsForSession(sessionId);
    _clearInstantReplayHistory(sessionId);

    final removedAi = _aiSessions.remove(sessionId);
    if (removedAi != null) {
      _retireAiHistory(removedAi);
      removedAi.dispose();
    }
    _composerSessions.remove(sessionId)?.dispose();
    _readerControllers.remove(sessionId)?.dispose();
    _openAiSessions.remove(sessionId);
    _manualInputEpochs.remove(sessionId);
    _observedAiTargets.remove(sessionId);
    _selectionResizeGuards.remove(sessionId)?.dispose();
    final selectionController = _selectionControllers.remove(sessionId);
    if (selectionController != null) {
      selectionController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        selectionController.dispose();
      });
    }

    final focusNode = _terminalFocusNodes.remove(sessionId);
    if (focusNode != null) {
      focusNode.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        focusNode.dispose();
      });
    }

    _mutateState(() {
      _readOnlySessionIds.remove(sessionId);
      _mobileTerminalFontScales.remove(sessionId);
      _mobileTerminalPinchStartScales.remove(sessionId);
      _osc1337AttentionEpochs.remove(sessionId);
      _lastOsc1337FireworksAt.remove(sessionId);
      _osc1337FireworksSerials.remove(sessionId);
      _lastActivityNotificationAt.remove(sessionId);
      _lastActivityNotificationAt.remove('activity-tab.$sessionId');
      _pendingActivityNotificationSessions.remove(sessionId);
      for (final pending in _pendingActivityNotificationSessions.values) {
        pending.remove(sessionId);
      }
      _activityNotificationTrailingTimers.remove(sessionId)?.cancel();
      _lastActivityFramePreviews.remove(sessionId);
      _lastNewOutputFramePreviews.remove(sessionId);
      _triggerMatchesBySession.remove(sessionId);
      _triggerRuleSignatures.remove(sessionId);
      _searchRefreshFrameSignatures.remove(sessionId);
      final searchHadSession =
          _searchMatchesBySession.containsKey(sessionId) ||
          _searchHits.any((hit) => hit.session.sessionId == sessionId);
      if (searchHadSession) {
        _searchMatchesBySession =
            Map.unmodifiable(<String, List<terminal.TerminalSearchMatch>>{
              for (final entry in _searchMatchesBySession.entries)
                if (entry.key != sessionId) entry.key: entry.value,
            });
        _searchHits = List.unmodifiable(
          _searchHits.where((hit) => hit.session.sessionId != sessionId),
        );
        _activeSearchIndex = _searchHits.isEmpty
            ? 0
            : _activeSearchIndex.clamp(0, _searchHits.length - 1);
        _lastSearchScopeSessionSignature = null;
      }
      _sessionsSeenForActivityNotifications.remove(sessionId);
      _sessionsSeenForNewOutputBadges.remove(sessionId);
      _sessionsWithNewOutput.remove(sessionId);

      final zmodem = _zmodemTransfers.remove(sessionId);
      _zmodemTransportFailureSessionIds.remove(sessionId);
      _pendingZmodemTerminalMessages.remove(sessionId);
      if (zmodem != null) {
        _zmodemAuthorizedTransferIds.remove('$sessionId:${zmodem.transferId}');
      }

      _annotations = [
        for (final annotation in _annotations)
          if (annotation.sessionId != sessionId) annotation,
      ];
      if (_zoomedPaneSessionId == sessionId) {
        _zoomedPaneSessionId = null;
      }
      if (_lastRenderableSessionId == sessionId) {
        _lastRenderableSessionId = null;
      }
      if (_hoveredTerminalLinkSessionId == sessionId) {
        _hoveredTerminalLink = null;
        _hoveredTerminalLinkSessionId = null;
      }
    });
  }

  void _clearPresentationStateForSessions(Iterable<String> sessionIds) {
    for (final sessionId in sessionIds.toList(growable: false)) {
      _clearPresentationStateForSession(sessionId);
    }
  }

  String get _emptyStateTitle {
    return _recentlyClosedLastSession
        ? context.l10n.shellLayoutIdle
        : context.l10n.startShellLayout;
  }

  String get _emptyStateMessage {
    return _recentlyClosedLastSession
        ? context.l10n.lastSessionClosedHelp
        : context.l10n.openNewTabToStart;
  }

  FocusNode _focusNodeFor(String sessionId) {
    return _terminalFocusNodes.putIfAbsent(sessionId, () {
      final focusNode = FocusNode(debugLabel: 'shell-terminal-$sessionId');
      focusNode.addListener(
        () => _handleTerminalFocusChanged(sessionId, focusNode),
      );
      return focusNode;
    });
  }

  void _handleTerminalFocusChanged(String sessionId, FocusNode focusNode) {
    final activeSessionId = ref.read(sessionControllerProvider).activeSessionId;
    final hasFocus = focusNode.hasFocus;
    if (activeSessionId != sessionId) {
      if (!hasFocus) {
        ref
            .read(terminalRuntimeControllerProvider)
            .setSessionFocused(sessionId, focused: false);
      }
      return;
    }
    ref
        .read(terminalRuntimeControllerProvider)
        .setSessionFocused(sessionId, focused: hasFocus);

    final shouldShowCue = hasFocus && _showReturningCueOnNextFocus;
    if (_activeTerminalHasFocus == hasFocus &&
        _showLayoutCue == shouldShowCue) {
      return;
    }

    _layoutCueTimer?.cancel();
    _layoutCueTimer = null;
    _mutateState(() {
      _activeTerminalHasFocus = hasFocus;
      if (hasFocus) {
        _showLayoutCue = shouldShowCue;
        _showReturningCueOnNextFocus = false;
      } else {
        _showLayoutCue = false;
      }
    });

    if (shouldShowCue) {
      _layoutCueTimer = Timer(_ShellScreenState._layoutCueDuration, () {
        if (!mounted || !_showLayoutCue) {
          return;
        }
        _mutateState(() {
          _showLayoutCue = false;
        });
      });
    }
  }

  void _scheduleLayoutCue(String title) {
    _showReturningCueOnNextFocus = true;
    _layoutCueTitle = title;
    _recentlyClosedLastSession = false;
  }

  void _scheduleReturningCue() {
    _scheduleLayoutCue(context.l10n.backInShell);
  }

  void _showScheduledLayoutCueNow() {
    if (!_showReturningCueOnNextFocus) {
      return;
    }
    _layoutCueTimer?.cancel();
    _layoutCueTimer = null;
    _mutateState(() {
      _showLayoutCue = true;
      _showReturningCueOnNextFocus = false;
    });
    _layoutCueTimer = Timer(_ShellScreenState._layoutCueDuration, () {
      if (!mounted || !_showLayoutCue) {
        return;
      }
      _mutateState(() {
        _showLayoutCue = false;
      });
    });
  }

  void _syncPresentationState(SessionState sessionState) {
    for (final tab in sessionState.tabs) {
      for (final pane in tab.effectivePanes) {
        _syncTriggerObservation(pane.sessionId);
      }
    }
    final currentTabCount = sessionState.tabs.length;
    _syncTabColorViewportListeners(sessionState);
    _seedInactiveSessionFrameBaselines(sessionState);
    _syncZoomedPaneState(sessionState);
    _syncHoveredTerminalLinkVisibility(sessionState);
    if (currentTabCount == 0 && _lastObservedTabCount > 0) {
      _recentlyClosedLastSession = true;
      _activeTerminalHasFocus = false;
      _showLayoutCue = false;
    } else if (currentTabCount > 0 && _lastObservedTabCount == 0) {
      _recentlyClosedLastSession = false;
    }
    if (sessionState.activeSessionId == null) {
      _activeTerminalHasFocus = false;
      _showLayoutCue = false;
      _isSearchOpen = false;

      _isSftpPanelOpen = false;
      _sftpPanelSessionId = null;
      _searchQuery = '';
      _searchErrorText = null;
      _searchMatchesBySession = const {};
      _searchHits = const [];
      _activeSearchIndex = 0;
      _lastSearchScopeSessionSignature = null;

      _layoutCueTimer?.cancel();
      _layoutCueTimer = null;
    } else {
      if (_isSftpPanelOpen &&
          (_sftpPanelSessionId != sessionState.activeSessionId ||
              _sftpTargetFor(sessionState, sessionState.activeSessionId) ==
                  null)) {
        _isSftpPanelOpen = false;
        _sftpPanelSessionId = null;
      }

      _syncSearchResultsForSessionScope(sessionState);
    }
    _lastObservedTabCount = currentTabCount;
  }

  void _syncTabColorViewportListeners(SessionState sessionState) {
    final sessionIds = <String>{
      for (final tab in sessionState.tabs)
        for (final pane in tab.effectivePanes) pane.sessionId,
    };
    for (final staleSessionId
        in _tabColorViewportControllers.keys
            .where((sessionId) => !sessionIds.contains(sessionId))
            .toList(growable: false)) {
      _detachTabColorViewportListener(staleSessionId);
    }

    final sessionController = ref.read(sessionControllerProvider.notifier);
    for (final sessionId in sessionIds) {
      final viewport = sessionController.existingViewportFor(sessionId);
      if (viewport == null) {
        _detachTabColorViewportListener(sessionId);
        continue;
      }
      if (identical(_tabColorViewportControllers[sessionId], viewport)) {
        continue;
      }
      _detachTabColorViewportListener(sessionId);
      _lastTabColors[sessionId] = viewport.frame.tabColor;
      void listener() {
        final nextColor = viewport.frame.tabColor;
        if (_lastTabColors[sessionId] == nextColor) {
          return;
        }
        _lastTabColors[sessionId] = nextColor;
        if (mounted) {
          _mutateState(() {});
        }
      }

      _tabColorViewportControllers[sessionId] = viewport;
      _tabColorViewportListeners[sessionId] = listener;
      viewport.addListener(listener);
    }
  }

  void _detachTabColorViewportListener(String sessionId) {
    final viewport = _tabColorViewportControllers.remove(sessionId);
    final listener = _tabColorViewportListeners.remove(sessionId);
    if (viewport != null && listener != null) {
      viewport.removeListener(listener);
    }
    _lastTabColors.remove(sessionId);
  }

  void _seedInactiveSessionFrameBaselines(SessionState sessionState) {
    final previousActiveSessionId = _lastObservedActiveSessionId;
    final activeSessionId = sessionState.activeSessionId;
    _lastObservedActiveSessionId = activeSessionId;
    if (previousActiveSessionId != activeSessionId) {
      unawaited(_osc72DragDropController.setActiveSession(activeSessionId));
    }
    if (previousActiveSessionId == null ||
        previousActiveSessionId == activeSessionId ||
        !sessionState.tabs.any(
          (tab) => tab.containsSession(previousActiveSessionId),
        )) {
      return;
    }

    final frame = ref
        .read(sessionControllerProvider.notifier)
        .existingViewportFor(previousActiveSessionId)
        ?.frame;
    if (frame == null) return;
    final preview = _framePreview(frame);
    if (preview != null) {
      _sessionsSeenForActivityNotifications.add(previousActiveSessionId);
      _lastActivityFramePreviews[previousActiveSessionId] = preview;
    }
    _sessionsSeenForNewOutputBadges.add(previousActiveSessionId);
    _lastNewOutputFramePreviews[previousActiveSessionId] = preview;
  }

  void _syncHoveredTerminalLinkVisibility(SessionState sessionState) {
    final sessionId = _hoveredTerminalLinkSessionId;
    if (sessionId == null) {
      return;
    }
    if (_sessionIsVisibleInLayout(sessionState, sessionId)) {
      return;
    }
    _hoveredTerminalLink = null;
    _hoveredTerminalLinkSessionId = null;
  }

  bool _sessionIsVisibleInLayout(SessionState sessionState, String sessionId) {
    final activeSessionId = sessionState.activeSessionId;
    if (activeSessionId == null) {
      return false;
    }
    final activeTab = _tabForSession(sessionState, activeSessionId);
    if (activeTab == null || !activeTab.containsSession(sessionId)) {
      return false;
    }
    final zoomedPaneSessionId = _zoomedPaneSessionId;
    if (zoomedPaneSessionId != null &&
        activeTab.containsSession(zoomedPaneSessionId)) {
      return sessionId == zoomedPaneSessionId;
    }
    return true;
  }

  void _syncZoomedPaneState(SessionState sessionState) {
    final zoomedPaneSessionId = _zoomedPaneSessionId;
    if (zoomedPaneSessionId == null) {
      return;
    }

    final zoomedTab = _tabForSession(sessionState, zoomedPaneSessionId);
    if (zoomedTab == null || zoomedTab.effectivePanes.length < 2) {
      _zoomedPaneSessionId = null;
    }
  }

  void _createSession(
    SessionController sessionController,
    TerminalProfile profile, {
    required bool returningToLayout,
  }) {
    if (returningToLayout) {
      _scheduleReturningCue();
    }
    _mobileConnectionsOpen = false;
    sessionController.createSession(_profileWithActiveLocalDirectory(profile));
    _focusSession(ref.read(sessionControllerProvider).activeSessionId);
  }

  TerminalProfile _profileWithActiveLocalDirectory(TerminalProfile profile) =>
      _profileWithLocalDirectory(
        profile,
        ref.read(sessionControllerProvider).activeSessionId,
      );

  TerminalProfile _profileWithLocalDirectory(
    TerminalProfile profile,
    String? sourceSessionId,
  ) {
    if (profile.isSsh) {
      return profile;
    }
    final sessionState = ref.read(sessionControllerProvider);
    final activePane = sourceSessionId == null
        ? null
        : _paneForSession(sessionState, sourceSessionId);
    if (activePane == null) {
      return profile;
    }
    final activeProfile = _profileForPane(activePane, sessionState.profiles);
    final currentDirectory = activePane.shellIntegration.currentDirectory
        ?.trim();
    if (activeProfile == null ||
        activeProfile.isSsh ||
        currentDirectory == null ||
        currentDirectory.isEmpty ||
        _shellHostIsRemote(activePane.shellIntegration.hostname)) {
      return profile;
    }
    return profile.copyWith(cwd: currentDirectory);
  }

  void _activateSession(
    SessionController sessionController,
    String sessionId, {
    bool requestFocus = true,
  }) {
    final sessionState = ref.read(sessionControllerProvider);
    _mutateState(() => _mobileConnectionsOpen = false);
    final targetTab = _tabForSession(sessionState, sessionId);
    final activeTab = _tabForSession(
      sessionState,
      sessionState.activeSessionId,
    );
    if (targetTab != null &&
        activeTab != null &&
        targetTab.sessionId == activeTab.sessionId) {
      _clearNewOutputForSession(sessionId);
    } else {
      _clearNewOutputForTab(targetTab);
    }
    _syncZoomedPaneForActivation(targetTab, sessionId);
    sessionController.activateSession(sessionId);
    if (requestFocus) {
      _focusSession(sessionId);
    }
  }

  void _syncZoomedPaneForActivation(TerminalTab? targetTab, String sessionId) {
    final zoomedPaneSessionId = _zoomedPaneSessionId;
    if (targetTab == null ||
        zoomedPaneSessionId == null ||
        zoomedPaneSessionId == sessionId ||
        !targetTab.containsSession(zoomedPaneSessionId)) {
      return;
    }

    _mutateState(() {
      _zoomedPaneSessionId = sessionId;
    });
  }

  TerminalTab? _tabForSession(SessionState sessionState, String? sessionId) {
    if (sessionId == null) {
      return null;
    }
    for (final tab in sessionState.tabs) {
      if (tab.containsSession(sessionId)) {
        return tab;
      }
    }
    return null;
  }

  bool _tabHasNewOutput(TerminalTab tab) {
    return tab.effectivePanes.any(
      (pane) => _sessionsWithNewOutput.contains(pane.sessionId),
    );
  }

  List<TerminalPane> _tabNewOutputPanes(TerminalTab tab) {
    final panes = tab.effectivePanes
        .where((pane) => _sessionsWithNewOutput.contains(pane.sessionId))
        .toList(growable: false);
    final activeSessionId = ref.read(sessionControllerProvider).activeSessionId;
    if (activeSessionId == null || panes.length < 2) {
      return panes;
    }
    return <TerminalPane>[
      for (final pane in panes)
        if (pane.sessionId != activeSessionId) pane,
      for (final pane in panes)
        if (pane.sessionId == activeSessionId) pane,
    ];
  }

  String _tabNewOutputTooltip(TerminalTab tab) {
    final panes = _tabNewOutputPanes(tab);
    if (panes.isEmpty || tab.effectivePanes.length < 2) {
      return context.l10n.newOutput;
    }
    final focusHint = panes.length == 1
        ? context.l10n.clickToFocusPane
        : context.l10n.clickFocusFirstPaneWithNewOutput;
    return [
      if (panes.length == 1)
        context.l10n.newOutputInSplitPane
      else
        context.l10n.newOutputInSplitPanes(panes.length),
      for (final pane in panes) _terminalPaneContextLine(pane.sessionId),
      focusHint,
    ].join('\n');
  }

  String _hiddenTabsNewOutputTooltip(Iterable<TerminalTab> tabs) {
    final targets = _hiddenTabsNewOutputTargets(tabs);
    if (targets.isEmpty) {
      return context.l10n.hiddenTabsHaveNewOutput;
    }
    final activeSessionId = ref.read(sessionControllerProvider).activeSessionId;
    if (targets.length == 1) {
      final target = targets.single;
      final needsFocus = target.pane.sessionId != activeSessionId;
      return [
        context.l10n.newOutputInHiddenTab,
        context.l10n.tabSessionDetails(
          _shellTabDisplayTitle(target.tab),
          target.tab.sessionId,
        ),
        _terminalPaneContextLine(target.pane.sessionId),
        if (needsFocus)
          context.l10n.clickToFocusPane
        else
          context.l10n.paneAlreadyFocused,
      ].join('\n');
    }
    final hasFocusableTarget = targets.any(
      (target) => target.pane.sessionId != activeSessionId,
    );
    return [
      context.l10n.newOutputInHiddenPanes(targets.length),
      for (final target in targets)
        '${_shellTabDisplayTitle(target.tab)} (${target.tab.sessionId}) - '
            '${_terminalPaneContextLine(target.pane.sessionId)}',
      if (hasFocusableTarget)
        context.l10n.clickFocusFirstPaneWithNewOutput
      else
        context.l10n.paneAlreadyFocused,
    ].join('\n');
  }

  String? _hiddenTabsNewOutputPaneSessionId(Iterable<TerminalTab> tabs) {
    final targets = _hiddenTabsNewOutputTargets(tabs);
    return targets.isEmpty ? null : targets.first.pane.sessionId;
  }

  List<_ShellHiddenNewOutputTarget> _hiddenTabsNewOutputTargets(
    Iterable<TerminalTab> tabs,
  ) {
    final targets = <_ShellHiddenNewOutputTarget>[];
    for (final tab in tabs) {
      for (final pane in _tabNewOutputPanes(tab)) {
        targets.add(_ShellHiddenNewOutputTarget(tab: tab, pane: pane));
      }
    }
    final activeSessionId = ref.read(sessionControllerProvider).activeSessionId;
    if (activeSessionId == null || targets.length < 2) {
      return targets;
    }
    return <_ShellHiddenNewOutputTarget>[
      for (final target in targets)
        if (target.pane.sessionId != activeSessionId) target,
      for (final target in targets)
        if (target.pane.sessionId == activeSessionId) target,
    ];
  }

  String? _tabNewOutputPaneSessionId(TerminalTab tab) {
    if (tab.effectivePanes.length < 2) {
      return null;
    }
    final panes = _tabNewOutputPanes(tab);
    return panes.isEmpty ? null : panes.first.sessionId;
  }

  Color _tabTerminalBackgroundColor(
    BuildContext context,
    SessionState sessionState,
    TerminalTab tab,
  ) {
    final profile = _profileForPane(tab.activePane, sessionState.profiles);
    return _terminalColorsForProfile(context, profile).canvasBackground;
  }

  Color? _tabProfileColor(SessionState sessionState, TerminalTab tab) {
    final dynamicColor = ref
        .read(sessionControllerProvider.notifier)
        .existingViewportFor(tab.activePane.sessionId)
        ?.frame
        .tabColor;
    if (dynamicColor != null) {
      return dynamicColor;
    }
    final profile = _profileForPane(tab.activePane, sessionState.profiles);
    return terminalViewportColorFromHex(profile?.appearance.colors.tab);
  }

  void _clearNewOutputForTab(TerminalTab? tab) {
    if (tab == null) {
      return;
    }
    var changed = false;
    for (final pane in tab.effectivePanes) {
      changed =
          _clearNewOutputForSession(pane.sessionId, notify: false) || changed;
    }
    if (changed && mounted) {
      _mutateState(() {});
    }
  }

  bool _clearNewOutputForSession(String sessionId, {bool notify = true}) {
    final changed = _sessionsWithNewOutput.remove(sessionId);
    if (changed && notify && mounted) {
      _mutateState(() {});
    }
    return changed;
  }

  String? _splitAxisConflictReason(
    SessionState sessionState,
    String? sessionId,
    TerminalSplitAxis requestedAxis,
  ) {
    if (sessionId == null) {
      return context.l10n.noActivePaneAvailable;
    }
    final tab = _tabForSession(sessionState, sessionId);
    if (tab == null || tab.paneFor(sessionId) == null) {
      return context.l10n.noActivePaneAvailable;
    }
    final controller = ref.read(sessionControllerProvider.notifier);
    final frame =
        controller.existingViewportFor(sessionId)?.frame ??
        (sessionState.activeSessionId == null
            ? null
            : controller
                  .existingViewportFor(sessionState.activeSessionId!)
                  ?.frame);
    if (frame == null) return context.l10n.noActivePaneAvailable;
    final primarySize = requestedAxis == TerminalSplitAxis.horizontal
        ? frame.viewportCols
        : frame.viewportRows;
    if (primarySize <= 0) {
      return null;
    }
    final minimumPrimarySize = _minimumPanePrimaryCells(requestedAxis);
    if (primarySize < minimumPrimarySize * 2) {
      return _minimumPaneSizeConflictReason(requestedAxis);
    }
    return null;
  }

  int _minimumPanePrimaryCells(TerminalSplitAxis axis) {
    return axis == TerminalSplitAxis.horizontal
        ? _ShellScreenState._minimumHorizontalPaneCols
        : _ShellScreenState._minimumVerticalPaneRows;
  }

  String _minimumPaneSizeConflictReason(TerminalSplitAxis axis) {
    return axis == TerminalSplitAxis.horizontal
        ? context.l10n.paneTooNarrow(
            _ShellScreenState._minimumHorizontalPaneCols,
          )
        : context.l10n.paneTooShort(_ShellScreenState._minimumVerticalPaneRows);
  }

  bool _sessionHasRenderableContent(
    SessionController sessionController,
    String sessionId,
  ) {
    final viewport = sessionController.existingViewportFor(sessionId);
    if (viewport == null) return false;
    if (viewport.frameVersion <= 0) {
      return false;
    }
    final frame = viewport.frame;
    if (frame.inlineImages.isNotEmpty) {
      return true;
    }
    for (final row in frame.rows) {
      if (row.text.trim().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  String? _displayedSessionIdFor(
    SessionController sessionController,
    SessionState sessionState,
    String? activeSessionId,
  ) {
    if (activeSessionId == null) {
      _lastRenderableSessionId = null;
      return null;
    }
    final activeTab = _tabForSession(sessionState, activeSessionId);
    // Exit is renderable recovery state even when SSH failed before its first frame.
    if (activeTab?.paneFor(activeSessionId)?.isExited == true) {
      _lastRenderableSessionId = activeSessionId;
      return activeSessionId;
    }
    final retainedSessionId = _lastRenderableSessionId;
    final retainedTab = _tabForSession(sessionState, retainedSessionId);
    if (activeTab != null &&
        retainedTab != null &&
        activeTab.sessionId == retainedTab.sessionId) {
      _lastRenderableSessionId = activeSessionId;
      return activeSessionId;
    }
    if (_sessionHasRenderableContent(sessionController, activeSessionId)) {
      _lastRenderableSessionId = activeSessionId;
      return activeSessionId;
    }
    return null;
  }

  void _scheduleRenderableSessionSwap(String sessionId) {
    if (!mounted) {
      return;
    }
    final activeSessionId = ref.read(sessionControllerProvider).activeSessionId;
    if (activeSessionId == sessionId && _lastRenderableSessionId != sessionId) {
      _mutateState(() {});
    }
  }

  bool _focusRelativePane(
    SessionController sessionController,
    TerminalTab activeTab,
    String activeSessionId, {
    required int delta,
  }) {
    final panes = activeTab.effectivePanes;
    if (panes.length < 2) {
      return false;
    }
    final activeIndex = panes.indexWhere(
      (pane) => pane.sessionId == activeSessionId,
    );
    if (activeIndex < 0) {
      return false;
    }
    final nextIndex = (activeIndex + delta) % panes.length;
    final normalizedIndex = nextIndex < 0
        ? nextIndex + panes.length
        : nextIndex;
    _scheduleLayoutCue(
      context.l10n.panePosition(normalizedIndex + 1, panes.length),
    );
    _activateSession(sessionController, panes[normalizedIndex].sessionId);
    return true;
  }

  bool _growActivePane(TerminalTab activeTab, String activeSessionId) {
    if (_growActivePaneUnavailableReason(activeTab, activeSessionId) != null) {
      return false;
    }
    ref.read(sessionControllerProvider.notifier).growPane(activeSessionId);
    return true;
  }

  String? _growActivePaneUnavailableReason(
    TerminalTab activeTab,
    String activeSessionId,
  ) {
    final panes = activeTab.effectivePanes;
    if (panes.length < 2 || !activeTab.containsSession(activeSessionId)) {
      return context.l10n.addAnotherPaneForAction;
    }

    if (_paneGrowthWouldShrinkSiblingTooFar(
      activeTab.effectivePaneLayout,
      activeSessionId,
    )) {
      return activeTab.splitAxis == TerminalSplitAxis.horizontal
          ? context.l10n.paneTooNarrow(
              _ShellScreenState._minimumHorizontalPaneCols,
            )
          : context.l10n.paneTooShort(
              _ShellScreenState._minimumVerticalPaneRows,
            );
    }

    final sessionController = ref.read(sessionControllerProvider.notifier);
    for (final pane in panes) {
      if (pane.sessionId == activeSessionId) {
        continue;
      }
      final frame = sessionController
          .existingViewportFor(pane.sessionId)
          ?.frame;
      if (frame == null) return context.l10n.noActivePaneAvailable;
      final primarySize = activeTab.splitAxis == TerminalSplitAxis.horizontal
          ? frame.viewportCols
          : frame.viewportRows;
      final minimumPrimarySize =
          activeTab.splitAxis == TerminalSplitAxis.horizontal
          ? _ShellScreenState._minimumHorizontalPaneCols
          : _ShellScreenState._minimumVerticalPaneRows;
      if (primarySize <= minimumPrimarySize) {
        return _minimumPaneSizeConflictReason(activeTab.splitAxis);
      }
    }
    return null;
  }

  bool _paneGrowthWouldShrinkSiblingTooFar(
    TerminalPaneLayoutNode node,
    String activeSessionId,
  ) {
    if (node.isLeaf) {
      return false;
    }
    final first = node.first!;
    final second = node.second!;
    if (first.containsSession(activeSessionId)) {
      if (!first.isLeaf) {
        return _paneGrowthWouldShrinkSiblingTooFar(first, activeSessionId);
      }
      return 1 - (node.ratio + _ShellScreenState._paneGrowRatioStep) <
          _ShellScreenState._minimumSiblingPaneRatio;
    }
    if (second.containsSession(activeSessionId)) {
      if (!second.isLeaf) {
        return _paneGrowthWouldShrinkSiblingTooFar(second, activeSessionId);
      }
      return node.ratio - _ShellScreenState._paneGrowRatioStep <
          _ShellScreenState._minimumSiblingPaneRatio;
    }
    return false;
  }

  String? _zoomedPaneManagementUnavailableReason(TerminalTab tab) {
    final zoomedPaneSessionId = _zoomedPaneSessionId;
    if (zoomedPaneSessionId == null ||
        !tab.containsSession(zoomedPaneSessionId)) {
      return null;
    }
    return context.l10n.unzoomActivePaneToManage;
  }

  bool _isSessionReadOnly(String sessionId) {
    return ref.read(referenceDemoModeProvider) ||
        _readOnlySessionIds.contains(sessionId);
  }

  String _visibleFrameText(String sessionId) {
    final frame = ref
        .read(sessionControllerProvider.notifier)
        .existingViewportFor(sessionId)
        ?.frame;
    if (frame == null) return '';
    final lines = <String>[
      for (final row in _logicalRows(frame.rows)) row.text.trimRight(),
    ];
    while (lines.isNotEmpty && lines.last.trim().isEmpty) {
      lines.removeLast();
    }
    return lines.join('\n');
  }

  String _scrollbackExportContent(String sessionId) {
    final historicalContent = ref
        .read(terminalRuntimeControllerProvider)
        .exportScrollbackText(sessionId);
    final hasHistoricalContent =
        historicalContent != null && historicalContent.trim().isNotEmpty;
    final content = hasHistoricalContent
        ? historicalContent
        : _visibleFrameText(sessionId);
    return content;
  }

  Future<File?> _exportVisibleFrame(String sessionId) async {
    final historicalContent = ref
        .read(terminalRuntimeControllerProvider)
        .exportScrollbackText(sessionId);
    final hasHistoricalContent =
        historicalContent != null && historicalContent.trim().isNotEmpty;
    final content = _scrollbackExportContent(sessionId);
    if (content.trim().isEmpty) return null;
    final supportDirectory = await getApplicationSupportDirectory();
    final exportDirectory = Directory(
      '${supportDirectory.path}/scrollback_exports',
    );
    final basename =
        'terminal-history-${DateTime.now().millisecondsSinceEpoch}';
    return LocalTerminalScrollbackExporter.write(
      directory: exportDirectory,
      basename: basename,
      export: LocalTerminalScrollbackExport(
        format: LocalTerminalExportFormat.plainText,
        content: content,
        metadata: <String, Object?>{
          'sessionId': sessionId,
          'scope': hasHistoricalContent
              ? 'historical-scrollback'
              : 'visible-frame',
          'capturedAt': DateTime.now().toIso8601String(),
        },
      ),
      policy: const LocalTerminalScrollbackExportPolicy(),
    );
  }

  Future<Directory?> _exportDiagnosticsBundle(SessionState state) async {
    final languageCode = Localizations.localeOf(context).languageCode;
    final runtime = ref.read(terminalRuntimeControllerProvider);
    final seenSessionIds = <String>{};
    final exports = <terminal.TerminalDiagnosticsExport>[];
    for (final tab in state.tabs) {
      for (final pane in tab.effectivePanes) {
        final sessionId = pane.sessionId;
        if (!seenSessionIds.add(sessionId) || !runtime.hasSession(sessionId)) {
          continue;
        }
        final export = runtime.exportSessionDiagnostics(sessionId);
        if (export != null) {
          exports.add(
            LocalTerminalDiagnosticsExporter.withShellCapabilities(
              export,
              pane.shellCapabilities,
              bootstrapPhase: pane.shellIntegration.bootstrapPhase,
              bootstrapSource: pane.shellIntegration.bootstrapSource,
              registrationChecks: pane.shellIntegration.registrationChecks,
            ),
          );
        }
      }
    }
    if (exports.isEmpty) {
      return null;
    }

    final supportDirectory = await getApplicationSupportDirectory();
    final exportDirectory = Directory(
      '${supportDirectory.path}/diagnostic_exports',
    );
    final basename = 'diagnostics-${DateTime.now().millisecondsSinceEpoch}';
    return LocalTerminalDiagnosticsExporter.write(
      directory: exportDirectory,
      basename: basename,
      exports: exports,
      languageCode: languageCode,
    );
  }

  Future<void> _showShellCapabilities(String sessionId) async {
    if (_isShellCapabilitiesOpen) return;
    _mutateState(() => _isShellCapabilitiesOpen = true);
    _publishAcceptanceSnapshot();
    try {
      await showDialog<void>(
        context: context,
        animationStyle: appDialogAnimation(context),
        builder: (dialogContext) => Consumer(
          builder: (context, ref, _) {
            final sessions = ref.watch(sessionControllerProvider);
            TerminalPane? pane;
            for (final tab in sessions.tabs) {
              pane = tab.paneFor(sessionId);
              if (pane != null) break;
            }
            return ShellCapabilitiesDialog(
              connectionChain: pane?.shellConnectionChain ?? const [],
              sessionExited: pane?.isExited ?? true,
              bootstrapPhase: pane?.shellIntegration.bootstrapPhase,
              bootstrapSource: pane?.shellIntegration.bootstrapSource,
              registrationChecks:
                  pane?.shellIntegration.registrationChecks ?? const {},
              sessionTitle: pane == null
                  ? context.l10n.shellCapabilitiesSessionClosed
                  : pane.title,
              capabilities:
                  pane?.shellCapabilities ??
                  const ShellIntegrationCapabilities.pending().withPolicy(
                    enabled: true,
                    supportedEmulation: true,
                    exited: true,
                  ),
              onClose: () => Navigator.of(dialogContext).pop(),
            );
          },
        ),
      );
    } finally {
      if (mounted) {
        _mutateState(() => _isShellCapabilitiesOpen = false);
        _publishAcceptanceSnapshot();
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: sessionId,
          activeSessionIdAfterClose: ref
              .read(sessionControllerProvider)
              .activeSessionId,
        );
      }
    }
  }

  void _toggleReadOnlySession(String sessionId) {
    if (_paneForSession(_sessionState, sessionId)?.isExited == true) return;
    _mutateState(() {
      if (!_readOnlySessionIds.add(sessionId)) {
        _readOnlySessionIds.remove(sessionId);
      }
      _revokeManualInput(sessionId);
    });
  }

  bool _splitActiveSession(
    SessionController sessionController,
    TerminalProfile profile,
    TerminalSplitAxis axis,
  ) {
    final currentState = ref.read(sessionControllerProvider);
    final activeSessionId = currentState.activeSessionId;
    if (activeSessionId == null) {
      sessionController.createSession(profile);
      _focusSession(ref.read(sessionControllerProvider).activeSessionId);
      return true;
    }
    return _splitSession(sessionController, activeSessionId, profile, axis);
  }

  bool _splitSession(
    SessionController sessionController,
    String targetSessionId,
    TerminalProfile profile,
    TerminalSplitAxis axis,
  ) {
    final currentState = ref.read(sessionControllerProvider);
    final targetTab = _tabForSession(currentState, targetSessionId);
    final conflictReason =
        (targetTab == null
            ? null
            : _zoomedPaneManagementUnavailableReason(targetTab)) ??
        _splitAxisConflictReason(currentState, targetSessionId, axis);
    if (conflictReason != null) {
      AppNotifications.show(context, SnackBar(content: Text(conflictReason)));
      return false;
    }
    // Use the selected pane's environment even if another pane has focus.
    final targetPane = _paneForSession(currentState, targetSessionId);
    final sourceProfile = targetPane == null
        ? profile
        : _profileForPane(targetPane, currentState.profiles) ?? profile;
    sessionController.splitSession(
      targetSessionId,
      _profileWithLocalDirectory(sourceProfile, targetSessionId),
      axis,
    );
    _focusSession(ref.read(sessionControllerProvider).activeSessionId);
    return true;
  }

  void _closeSession(
    SessionController sessionController,
    SessionState sessionState,
    String sessionId,
  ) {
    unawaited(
      _closeSessionAfterRecordingGate(
        sessionController,
        sessionState,
        sessionId,
      ),
    );
  }

  Future<void> _closeSessionAfterRecordingGate(
    SessionController sessionController,
    SessionState sessionState,
    String sessionId,
  ) async {
    if (!_closingSessionIds.add(sessionId)) return;
    try {
      if (_sessionSourceInUse(sessionId)) {
        _showShellSnackBar(context.l10n.mobileSessionReferencedByAi);
        return;
      }
      final approved = _closeProtectionSnapshot(sessionId, wholeTab: false);
      if (approved == null || !await _confirmProtectedClose(approved)) return;
      if (!_closeProtectionStillValid(approved)) return;
      final currentState = ref.read(sessionControllerProvider);
      final closesLastSession =
          currentState.tabs.length == 1 &&
          currentState.tabs.single.effectivePanes.length == 1;
      if (!await sessionController.closeSession(
        sessionId,
        canClose: () => _closeProtectionStillValid(approved),
      )) {
        return;
      }
      if (!mounted) return;
      if (closesLastSession) {
        _recentlyClosedLastSession = true;
      }
      _clearPresentationStateForSession(sessionId);
      final nextActiveSessionId = ref
          .read(sessionControllerProvider)
          .activeSessionId;
      if (nextActiveSessionId != null) {
        _scheduleReturningCue();
        _focusSession(nextActiveSessionId);
      }
    } finally {
      _closingSessionIds.remove(sessionId);
    }
  }

  void _closeTab(
    SessionController sessionController,
    SessionState sessionState,
    String tabSessionId,
  ) {
    unawaited(
      _closeTabAfterRecordingGate(
        sessionController,
        sessionState,
        tabSessionId,
      ),
    );
  }

  Future<void> _closeTabAfterRecordingGate(
    SessionController sessionController,
    SessionState sessionState,
    String tabSessionId,
  ) async {
    // A tab keeps its stable ID after the original split pane has closed.
    // Resolve the tab identity directly instead of looking for a live pane.
    final target = ref
        .read(sessionControllerProvider)
        .tabs
        .where((tab) => tab.sessionId == tabSessionId)
        .firstOrNull;
    if (target == null) return;
    final closingSessionIds = target.effectivePanes
        .map((pane) => pane.sessionId)
        .toSet();
    if (closingSessionIds.any(_closingSessionIds.contains)) return;
    _closingSessionIds.addAll(closingSessionIds);
    try {
      if (target.effectivePanes.any(
        (pane) => _sessionSourceInUse(
          pane.sessionId,
          closingSessions: closingSessionIds,
        ),
      )) {
        _showShellSnackBar(context.l10n.mobileSessionReferencedByAi);
        return;
      }
      final approved = _closeProtectionSnapshot(tabSessionId, wholeTab: true);
      if (approved == null || !await _confirmProtectedClose(approved)) return;
      if (!_closeProtectionStillValid(approved)) return;
      final closesLastTab =
          ref.read(sessionControllerProvider).tabs.length == 1;
      final closeCompleted = await sessionController.closeTab(
        tabSessionId,
        canClose: () => _closeProtectionStillValid(approved),
      );
      if (!mounted) return;
      final currentState = ref.read(sessionControllerProvider);
      final remainingSessionIds = currentState.tabs
          .expand((tab) => tab.effectivePanes)
          .map((pane) => pane.sessionId)
          .toSet();
      final removedSessionIds = target.effectivePanes
          .map((pane) => pane.sessionId)
          .where((sessionId) => !remainingSessionIds.contains(sessionId))
          .toList(growable: false);
      // Native close is per pane. A later pane can become busy after an earlier
      // pane closed, so reconcile presentation resources even when the tab-wide
      // operation returns false.
      _clearPresentationStateForSessions(removedSessionIds);
      final nextActiveSessionId = currentState.activeSessionId;
      if (removedSessionIds.isNotEmpty && nextActiveSessionId != null) {
        _scheduleReturningCue();
        _focusSession(nextActiveSessionId);
      }
      if (!closeCompleted) {
        return;
      }
      if (closesLastTab) {
        _recentlyClosedLastSession = true;
      }
      if (nextActiveSessionId != null && removedSessionIds.isEmpty) {
        _scheduleReturningCue();
        _focusSession(nextActiveSessionId);
      }
    } finally {
      _closingSessionIds.removeAll(closingSessionIds);
    }
  }

  void _focusSession(String? sessionId) {
    if (!mounted || sessionId == null) {
      return;
    }
    final owner = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      final currentOwner = FocusManager.instance.primaryFocus;
      // Explicit takeover removes the old AI/observer focus. A dismissed menu
      // can also leave only the shell route's scope while its former scope is
      // disabled. These fallbacks are not a new editor chosen by the user.
      final releasedOwner =
          currentOwner == null ||
          (identical(currentOwner, FocusScope.of(context)) &&
              owner?.canRequestFocus == false);
      if (ref.read(sessionControllerProvider).activeSessionId != sessionId ||
          _shellModalInputBlocked ||
          (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          (currentOwner != owner && !releasedOwner) ||
          _readerControllers[sessionId]?.blocksInput == true ||
          !_sessionExists(sessionId) ||
          _mobileSessionsOpen ||
          (context.usesMobileNavigation && _mobileConnectionsOpen)) {
        return;
      }
      if (_openAiSessions.contains(sessionId)) {
        if (!_mobileRequiresLlm && !_observedAiTargets.containsKey(sessionId)) {
          _aiSessions[sessionId]?.requestDraftFocus();
        }
        return;
      }
      final composer = _composerSessions[sessionId];
      final focusNode =
          composer?.enabled == true &&
              composer!.controller.ownership == terminal.ComposerOwnership.ready
          ? composer.editorFocus
          : _focusNodeFor(sessionId);
      if (focusNode.canRequestFocus) focusNode.requestFocus();
    });
  }

  void _restoreSessionFocus({
    required String? activeSessionIdBeforeOpen,
    required String? activeSessionIdAfterClose,
  }) {
    if (activeSessionIdBeforeOpen == null ||
        activeSessionIdAfterClose != activeSessionIdBeforeOpen) {
      return;
    }
    _scheduleReturningCue();
    final focusNode = _focusNodeFor(activeSessionIdBeforeOpen);
    if (focusNode.hasFocus) {
      _showScheduledLayoutCueNow();
      return;
    }
    _focusSession(activeSessionIdBeforeOpen);
  }

  TerminalProfile? _profileForId(
    List<TerminalProfile> profiles,
    String? profileId,
  ) {
    if (profiles.isEmpty || profileId == null) {
      return null;
    }
    for (final profile in profiles) {
      if (profile.id == profileId) {
        return profile;
      }
    }
    return null;
  }

  TerminalProfile? _effectiveDefaultProfileFor(
    List<TerminalProfile> profiles,
    String? effectiveDefaultProfileId,
  ) {
    return _profileForId(profiles, effectiveDefaultProfileId) ??
        (profiles.isEmpty ? null : profiles.first);
  }

  TerminalProfile? _profileForPane(
    TerminalPane pane,
    List<TerminalProfile> profiles,
  ) {
    return pane.profileSnapshot ?? _profileForId(profiles, pane.profileId);
  }

  terminal.TerminalViewportColors _terminalColorsForProfile(
    BuildContext context,
    TerminalProfile? profile,
  ) {
    return resolveTerminalColors(
      context,
      profileAppearance: profile?.appearance,
    ).viewport;
  }

  String _defaultSummary(
    List<TerminalProfile> profiles,
    String? configuredDefaultProfileId,
    String? effectiveDefaultProfileId,
  ) {
    final effectiveProfile = _effectiveDefaultProfileFor(
      profiles,
      effectiveDefaultProfileId,
    );
    if (configuredDefaultProfileId == null) {
      return context.l10n.currentNewTabProfile(
        effectiveProfile?.name ?? context.l10n.noProfileAvailable,
      );
    }
    final configuredProfile = _profileForId(
      profiles,
      configuredDefaultProfileId,
    );
    return context.l10n.configuredDefaultProfile(
      configuredProfile?.name ??
          effectiveProfile?.name ??
          context.l10n.noProfileAvailable,
    );
  }
}

class _ShellHiddenNewOutputTarget {
  const _ShellHiddenNewOutputTarget({required this.tab, required this.pane});

  final TerminalTab tab;
  final TerminalPane pane;
}
