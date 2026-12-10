part of 'shell_screen.dart';

enum _TerminalLinkMenuAction { open, copy, copyText, inspect }

extension _ShellScreenStateTerminalLayout on _ShellScreenState {
  void _startSessionDrag(_ShellSessionDragData data) {
    final sessionState = ref.read(sessionControllerProvider);
    String? fallbackTargetSessionId;
    if (data.origin == _ShellSessionDragOrigin.tab &&
        sessionState.activeSessionId == data.sessionId &&
        sessionState.tabs.length > 1) {
      final sourceIndex = sessionState.tabs.indexWhere(
        (tab) => tab.containsSession(data.sessionId),
      );
      if (sourceIndex != -1) {
        final targetIndex = sourceIndex > 0 ? sourceIndex - 1 : sourceIndex + 1;
        fallbackTargetSessionId =
            sessionState.tabs[targetIndex].activeSessionId;
      }
    }
    _mutateState(() {
      _sessionDragData = data;
      _sessionDragGlobalPosition = null;
      _sessionPaneDropTarget = null;
      _sessionDropOverTabStrip = false;
      _sessionTabDropInsertionIndex = null;
      _sessionDragFallbackTargetSessionId = fallbackTargetSessionId;
    });
  }

  void _updateSessionDrag(_ShellSessionDragData data, Offset globalPosition) {
    if (_sessionDragData?.sessionId != data.sessionId) {
      return;
    }
    _sessionDragGlobalPosition = globalPosition;
    final tabStripState = _sessionDropTabStripKey.currentState;
    final pointerOverTabStrip =
        tabStripState != null &&
        tabStripState.containsGlobalPosition(globalPosition);
    final overTabStrip =
        data.origin == _ShellSessionDragOrigin.pane && pointerOverTabStrip;
    final nextTabInsertionIndex = overTabStrip
        ? tabStripState.insertionIndexForGlobalPosition(globalPosition)
        : null;
    final nextPaneTarget = overTabStrip
        ? null
        : _resolvePaneDropTarget(
            data,
            globalPosition,
            ref.read(sessionControllerProvider),
          );
    final currentPaneTarget = _sessionPaneDropTarget;
    final paneTargetChanged =
        currentPaneTarget?.sessionId != nextPaneTarget?.sessionId ||
        currentPaneTarget?.edge != nextPaneTarget?.edge ||
        currentPaneTarget?.displaySessionId != nextPaneTarget?.displaySessionId;
    if (paneTargetChanged ||
        _sessionDropOverTabStrip != overTabStrip ||
        _sessionTabDropInsertionIndex != nextTabInsertionIndex) {
      _mutateState(() {
        _sessionPaneDropTarget = nextPaneTarget;
        _sessionDropOverTabStrip = overTabStrip;
        _sessionTabDropInsertionIndex = nextTabInsertionIndex;
      });
    }
  }

  void _finishSessionDrag(
    SessionController sessionController,
    _ShellSessionDragData data,
  ) {
    if (_sessionDragData?.sessionId != data.sessionId) {
      return;
    }
    final globalPosition = _sessionDragGlobalPosition;
    final paneTarget = _sessionPaneDropTarget;
    final dropOverTabStrip = _sessionDropOverTabStrip;
    final tabInsertionIndex = _sessionTabDropInsertionIndex;
    final tabStripState = _sessionDropTabStripKey.currentState;
    _mutateState(() {
      _sessionDragData = null;
      _sessionDragGlobalPosition = null;
      _sessionPaneDropTarget = null;
      _sessionDropOverTabStrip = false;
      _sessionTabDropInsertionIndex = null;
      _sessionDragFallbackTargetSessionId = null;
    });

    var moved = false;
    if (data.origin == _ShellSessionDragOrigin.pane &&
        dropOverTabStrip &&
        globalPosition != null &&
        tabStripState != null &&
        tabInsertionIndex != null) {
      moved = sessionController.detachPaneToTab(
        sessionId: data.sessionId,
        insertionIndex: tabInsertionIndex,
      );
      if (moved) {
        _scheduleLayoutCue(context.l10n.movedToNewTab);
      }
    } else if (paneTarget != null) {
      moved = sessionController.moveSessionToPane(
        sourceSessionId: data.sessionId,
        targetSessionId: paneTarget.sessionId,
        axis: paneTarget.axis,
        before: paneTarget.before,
      );
      if (moved) {
        _scheduleLayoutCue(paneTarget.label);
      }
    }

    if (moved && _zoomedPaneSessionId != null) {
      _mutateState(() {
        _zoomedPaneSessionId = null;
      });
    }
  }

  void _cancelSessionDrag(_ShellSessionDragData data) {
    if (_sessionDragData?.sessionId != data.sessionId) {
      return;
    }
    _mutateState(() {
      _sessionDragData = null;
      _sessionDragGlobalPosition = null;
      _sessionPaneDropTarget = null;
      _sessionDropOverTabStrip = false;
      _sessionTabDropInsertionIndex = null;
      _sessionDragFallbackTargetSessionId = null;
    });
  }

  _ShellPaneDropTarget? _resolvePaneDropTarget(
    _ShellSessionDragData data,
    Offset globalPosition,
    SessionState sessionState,
  ) {
    if (_zoomedPaneSessionId != null) {
      return null;
    }
    for (final entry in _paneDropTargetKeys.entries) {
      final previewSessionId = entry.key.sessionId;
      var targetSessionId = previewSessionId;
      if (previewSessionId == data.sessionId) {
        final fallbackTargetSessionId = _sessionDragFallbackTargetSessionId;
        if (fallbackTargetSessionId == null) {
          continue;
        }
        targetSessionId = fallbackTargetSessionId;
      }
      final rect = _globalRectFor(entry.value);
      if (rect == null || !rect.contains(globalPosition)) {
        continue;
      }
      final horizontalPosition =
          (globalPosition.dx - rect.center.dx) / (rect.width / 2);
      final verticalPosition =
          (globalPosition.dy - rect.center.dy) / (rect.height / 2);
      final edge = horizontalPosition.abs() >= verticalPosition.abs()
          ? horizontalPosition < 0
                ? _ShellPaneDropEdge.left
                : _ShellPaneDropEdge.right
          : verticalPosition < 0
          ? _ShellPaneDropEdge.top
          : _ShellPaneDropEdge.bottom;
      final target = _ShellPaneDropTarget(
        sessionId: targetSessionId,
        edge: edge,
        previewSessionId: previewSessionId == targetSessionId
            ? null
            : previewSessionId,
      );
      if (_splitAxisConflictReason(
            sessionState,
            targetSessionId,
            target.axis,
          ) !=
          null) {
        return null;
      }
      return target;
    }
    return null;
  }

  Rect? _globalRectFor(GlobalKey key) {
    final renderObject = key.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  GlobalKey _paneDropTargetKey(String tabId, String sessionId) {
    return _paneDropTargetKeys.putIfAbsent((
      tabId: tabId,
      sessionId: sessionId,
    ), () => GlobalKey(debugLabel: 'shell-pane-drop-target-$sessionId'));
  }

  GlobalKey _terminalViewportKey(String tabId, String sessionId) {
    return _terminalViewportKeys.putIfAbsent((
      tabId: tabId,
      sessionId: sessionId,
    ), () => GlobalKey(debugLabel: 'terminal-viewport-$tabId-$sessionId'));
  }

  _ShellPaneDropTarget? _dropTargetForPane(String sessionId) {
    final target = _sessionPaneDropTarget;
    return target?.displaySessionId == sessionId ? target : null;
  }

  Widget _buildTerminalLayout({
    required BuildContext context,
    required SessionController sessionController,
    required SessionState sessionState,
    required TerminalTab activeTab,
    required String activeSessionId,
    required AppThemeTokens palette,
    required KeyEventResult Function(KeyEvent event) onHostKeyEvent,
    Widget? mobileControls,
  }) {
    final zoomedPaneSessionId = _zoomedPaneSessionId;
    final zoomedPane = zoomedPaneSessionId == null
        ? null
        : activeTab.paneFor(zoomedPaneSessionId);
    final paneLayout = context.usesMobileNavigation
        ? TerminalPaneLayoutNode.leaf(
            activeTab.paneFor(activeSessionId) ?? activeTab.activePane,
          )
        : zoomedPane == null
        ? activeTab.effectivePaneLayout
        : TerminalPaneLayoutNode.leaf(zoomedPane);
    final terminalBackground = _tabTerminalBackgroundColor(
      context,
      sessionState,
      activeTab,
    );

    return RepaintBoundary(
      key: const Key('shell-terminal-surface'),
      child: DecoratedBox(
        decoration: BoxDecoration(color: terminalBackground),
        child: _buildTerminalPaneLayoutNode(
          context: context,
          sessionController: sessionController,
          sessionState: sessionState,
          node: paneLayout,
          activeTab: activeTab,
          activeSessionId: activeSessionId,
          palette: palette,
          terminalBackground: terminalBackground,
          onHostKeyEvent: onHostKeyEvent,
          mobileControls: mobileControls,
        ),
      ),
    );
  }

  Widget _buildTerminalPaneLayoutNode({
    required BuildContext context,
    required SessionController sessionController,
    required SessionState sessionState,
    required TerminalPaneLayoutNode node,
    required TerminalTab activeTab,
    required String activeSessionId,
    required AppThemeTokens palette,
    required Color terminalBackground,
    required KeyEventResult Function(KeyEvent event) onHostKeyEvent,
    Widget? mobileControls,
  }) {
    if (node.isLeaf) {
      final pane = node.pane!;
      return _buildTerminalPane(
        context: context,
        sessionController: sessionController,
        sessionState: sessionState,
        pane: pane,
        activeTab: activeTab,
        isActive: pane.sessionId == activeSessionId,
        palette: palette,
        onHostKeyEvent: onHostKeyEvent,
        mobileControls: pane.sessionId == activeSessionId
            ? mobileControls
            : null,
      );
    }

    final direction = node.splitAxis == TerminalSplitAxis.horizontal
        ? Axis.horizontal
        : Axis.vertical;
    final first = node.first!;
    final second = node.second!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availablePrimarySize =
            (direction == Axis.horizontal
                ? constraints.maxWidth
                : constraints.maxHeight) -
            _ShellScreenState._paneDividerDragThickness;
        double ratioForDelta(double primaryDelta) {
          if (availablePrimarySize <= 0 || !availablePrimarySize.isFinite) {
            return node.ratio;
          }
          final constrained = _constrainedPaneSplitRatio(
            sessionController,
            node,
            node.ratio + (primaryDelta / availablePrimarySize),
          );
          // Read the same model clamp that resizePaneSplit applies, so spoken
          // next values and boundary actions match the committed layout.
          return node.resizeSplit(node.id, constrained).ratio;
        }

        return Flex(
          direction: direction,
          children: [
            Expanded(
              flex: math.max(1, (node.ratio * 1000).round()),
              child: _buildTerminalPaneLayoutNode(
                context: context,
                sessionController: sessionController,
                sessionState: sessionState,
                node: first,
                activeTab: activeTab,
                activeSessionId: activeSessionId,
                palette: palette,
                terminalBackground: terminalBackground,
                onHostKeyEvent: onHostKeyEvent,
                mobileControls: mobileControls,
              ),
            ),
            _PaneDividerHandle(
              key: Key(
                'shell-pane-divider-${first.firstLeafId}-${second.firstLeafId}',
              ),
              direction: direction,
              thickness: _ShellScreenState._paneDividerDragThickness,
              terminalBackground: terminalBackground,
              palette: palette,
              ratio: node.ratio,
              increasedRatio: ratioForDelta(_PaneDividerHandle.keyboardStep),
              decreasedRatio: ratioForDelta(-_PaneDividerHandle.keyboardStep),
              onDragUpdate: (primaryDelta) {
                final constrainedRatio = ratioForDelta(primaryDelta);
                if ((constrainedRatio - node.ratio).abs() < 0.0001) {
                  return;
                }
                sessionController.resizePaneSplit(
                  first.firstLeafId,
                  node.id,
                  constrainedRatio,
                );
              },
            ),
            Expanded(
              flex: math.max(1, ((1 - node.ratio) * 1000).round()),
              child: _buildTerminalPaneLayoutNode(
                context: context,
                sessionController: sessionController,
                sessionState: sessionState,
                node: second,
                activeTab: activeTab,
                activeSessionId: activeSessionId,
                palette: palette,
                terminalBackground: terminalBackground,
                onHostKeyEvent: onHostKeyEvent,
                mobileControls: mobileControls,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _unavailableTerminalPane(
    BuildContext context,
    SessionController sessionController,
    TerminalPane pane,
    AppThemeTokens palette,
    bool isActive,
  ) {
    // A task's text and recovery controls do not depend on a native viewport.
    if (_openAiSessions.contains(pane.sessionId)) {
      return _aiOverlay(
        pane.sessionId,
        palette,
        targetLabel: pane.executionTargetLabel,
        paneContext: context,
        active: isActive,
      );
    }
    if (pane.isExited && pane.profileSnapshot?.isSsh == true) {
      return Align(
        alignment: Alignment.topCenter,
        child: MobileDisconnectedSessionNotice(
          key: Key('mobile-disconnected-notice-${pane.sessionId}'),
          sessionId: pane.sessionId,
          reconnected:
              _sessionState.liveReconnectionFor(pane.sessionId) != null,
          exitCode: pane.exitCode,
          onReconnect: () => unawaited(_reconnectMobileSession(pane.sessionId)),
        ),
      );
    }
    final chinese = Localizations.localeOf(context).languageCode == 'zh';
    return Center(
      key: Key('terminal-unavailable-${pane.sessionId}'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(chinese ? '终端会话已不可用' : 'Terminal session unavailable'),
            const SizedBox(height: 12),
            TextButton(
              key: Key('terminal-unavailable-ai-${pane.sessionId}'),
              onPressed: () => _openAi(pane.sessionId),
              child: Text(chinese ? '查看 AI 任务' : 'View AI task'),
            ),
            TextButton(
              onPressed: () =>
                  unawaited(sessionController.closeSession(pane.sessionId)),
              child: Text(chinese ? '关闭会话' : 'Close session'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTerminalPane({
    required BuildContext context,
    required SessionController sessionController,
    required SessionState sessionState,
    required TerminalPane pane,
    required TerminalTab activeTab,
    required bool isActive,
    required AppThemeTokens palette,
    required KeyEventResult Function(KeyEvent event) onHostKeyEvent,
    Widget? mobileControls,
  }) {
    final sessionId = pane.sessionId;
    final viewportController = sessionController.existingViewportFor(sessionId);
    if (viewportController == null) {
      return _unavailableTerminalPane(
        context,
        sessionController,
        pane,
        palette,
        isActive,
      );
    }
    final graphicsCache = sessionController.graphicsCacheFor(sessionId);
    final focusNode = _focusNodeFor(sessionId);
    final selectionController = _selectionControllers.putIfAbsent(
      sessionId,
      SelectionController.new,
    );
    final profile = _profileForPane(pane, sessionState.profiles);
    final terminalConfig = profile?.toSessionConfig();
    final sessionReadOnly = pane.isExited || _isSessionReadOnly(sessionId);
    final readerController = _readerFor(sessionId);
    final inputEpoch = _manualInputEpochs.putIfAbsent(
      sessionId,
      () => ++_manualInputSerial,
    );
    final baseTerminalFont =
        terminalConfig?.display.font ?? const terminal.TerminalFontConfig();
    final effectiveTerminalFont = defaultTargetPlatform == TargetPlatform.iOS
        ? _mobileFontFor(sessionId, baseTerminalFont)
        : baseTerminalFont;
    final terminalColors = _terminalColorsForProfile(context, profile);
    // Capture the container while the element is active. Input callbacks must
    // read current ownership without an ancestor lookup during teardown.
    final inputOwnerContainer = ProviderScope.containerOf(
      context,
      listen: false,
    );
    // Focus loss is a system report for the previous pane, which may already
    // be inactive. It still loses permission with every explicit revocation.
    // These callbacks also run during viewport teardown, without looking up
    // ancestors from the deactivated ShellScreen element.
    bool inputRevoked() =>
        !mounted ||
        sessionReadOnly ||
        inputEpoch != _manualInputEpoch(sessionId) ||
        readerController.blocksInput ||
        _readOnlySessionIds.contains(sessionId) ||
        _openAiSessions.contains(sessionId);

    void activateForPointer(PointerDownEvent event) {
      // Inspecting another pane must not transfer its input ownership. This
      // runs before the native viewport emits the press, not in its ancestor
      // Listener after the event has already reached the input sink.
      if (mounted &&
          event.buttons != 0 &&
          (event.buttons & kSecondaryMouseButton) == 0 &&
          inputOwnerContainer.read(sessionControllerProvider).activeSessionId !=
              sessionId) {
        _activateSession(sessionController, sessionId);
      }
    }

    final inputController = TerminalInputController(
      sessionId: sessionId,
      runtime: ref.read(terminalRuntimeControllerProvider),
      readFrame: () => viewportController.frame,
      emulation:
          terminalConfig?.emulation ?? terminal.TerminalEmulation.xterm256,
      readSelection: () => _selectionTextForSession(
        sessionController,
        sessionId,
        selectionController,
      ),
      copySelection: (text) => ClipboardBridge.copyWithFeedback(context, text),
      readClipboard: ClipboardBridge.paste,
      readOnly: () =>
          inputRevoked() ||
          inputOwnerContainer.read(sessionControllerProvider).activeSessionId !=
              sessionId,
      readOnlyFocusLoss: inputRevoked,
    );
    final composerSession = !sessionReadOnly
        ? _composerFor(sessionId)
        : _composerSessions[sessionId];
    _composerSessions[sessionId]?.updateEnvironment(
      pane,
      readOnly: sessionReadOnly,
    );
    if (isActive &&
        !_mobileConnectionsOpen &&
        composerSession?.enabled == true &&
        !_openAiSessions.contains(sessionId)) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _ensureUnifiedWorkspace(sessionId),
      );
    }
    final annotations = _annotationsForSession(sessionId);

    final terminalViewportPadding = _terminalViewportPaddingFor(sessionState);
    final defaultProfile = _effectiveDefaultProfileFor(
      sessionState.profiles,
      sessionState.defaultProfileId,
    );
    final showsPaneHeader =
        !context.usesMobileNavigation && activeTab.effectivePanes.length > 1;
    final splitRightUnavailableReason = _splitAxisConflictReason(
      sessionState,
      sessionId,
      TerminalSplitAxis.horizontal,
    );
    final splitDownUnavailableReason = _splitAxisConflictReason(
      sessionState,
      sessionId,
      TerminalSplitAxis.vertical,
    );
    final paneManagementBlockedReason = _zoomedPaneManagementUnavailableReason(
      activeTab,
    );
    final splitRightBlockedReason =
        paneManagementBlockedReason ?? splitRightUnavailableReason;
    final splitDownBlockedReason =
        paneManagementBlockedReason ?? splitDownUnavailableReason;
    final paneIndex = math.max(
      0,
      activeTab.effectivePanes.indexWhere(
        (pane) => pane.sessionId == sessionId,
      ),
    );
    final hasHoveredLink = _hoveredTerminalLinkSessionId == sessionId;
    final showSearch =
        isActive && _isSearchOpen && !_openAiSessions.contains(sessionId);
    Widget buildSearchBar() => _TerminalSearchBar(
      query: _searchQuery,
      matches: _searchHits.length,
      activeIndex: _activeSearchIndex,
      searchScope: _searchScope,
      searchMode: _searchMode,
      errorText: _searchErrorText,
      palette: palette,
      focusNode: _searchFocusNode,
      focusRequestSerial: _searchFocusRequestSerial,
      onChanged: _searchScrollback,
      onClear: _clearSearch,
      onScopeChanged: _setSearchScope,
      onModeChanged: _setSearchMode,
      onPrevious: () => _moveSearchMatch(1),
      onNext: () => _moveSearchMatch(-1),
      onClose: _closeSearch,
    );
    final paneView = LayoutBuilder(
      key: _paneDropTargetKey(activeTab.sessionId, sessionId),
      builder: (context, constraints) {
        if (!identical(
          sessionController.existingViewportFor(sessionId),
          viewportController,
        )) {
          return _unavailableTerminalPane(
            context,
            sessionController,
            pane,
            palette,
            isActive,
          );
        }
        final inlineSearch =
            context.usesMobileNavigation || constraints.maxWidth < 600;
        final dropTarget = _dropTargetForPane(sessionId);
        final compactDisconnected =
            pane.isExited &&
            context.usesMobileNavigation &&
            constraints.maxHeight < 280;
        final paneHeader = showsPaneHeader
            ? Consumer(
                builder: (context, ref, _) {
                  final title = ref.watch(
                    sessionControllerProvider.select(
                      (state) =>
                          _paneForSession(state, sessionId)?.title ??
                          pane.title,
                    ),
                  );
                  return ListenableBuilder(
                    listenable: viewportController,
                    builder: (context, _) {
                      return _TerminalPaneHeader(
                        key: Key('shell-pane-header-$sessionId'),
                        palette: palette,
                        sessionId: sessionId,
                        title: title,
                        paneNumber: paneIndex + 1,
                        subtitle: context.l10n.panePosition(
                          paneIndex + 1,
                          activeTab.effectivePanes.length,
                        ),
                        isActive: isActive,
                        isZoomed: _zoomedPaneSessionId == sessionId,
                        canZoom: activeTab.effectivePanes.length > 1,
                        indicators: _paneHeaderIndicatorsFor(
                          pane,
                          readOnly: _isSessionReadOnly(sessionId),
                        ),
                        onActivate: () =>
                            _activateSession(sessionController, sessionId),
                        dragData: _ShellSessionDragData(
                          sessionId: sessionId,
                          title: title,
                          origin: _ShellSessionDragOrigin.pane,
                        ),
                        onDragStarted: _startSessionDrag,
                        onDragUpdated: _updateSessionDrag,
                        onDragEnded: (data) =>
                            _finishSessionDrag(sessionController, data),
                        splitRightTooltip: splitRightBlockedReason == null
                            ? context.l10n.splitRight
                            : context.l10n.splitRightUnavailableReason(
                                splitRightBlockedReason,
                              ),
                        onSplitRight:
                            defaultProfile == null ||
                                splitRightBlockedReason != null
                            ? null
                            : () => _splitSession(
                                sessionController,
                                sessionId,
                                defaultProfile,
                                TerminalSplitAxis.horizontal,
                              ),
                        splitDownTooltip: splitDownBlockedReason == null
                            ? context.l10n.splitDown
                            : context.l10n.splitDownUnavailableReason(
                                splitDownBlockedReason,
                              ),
                        onSplitDown:
                            defaultProfile == null ||
                                splitDownBlockedReason != null
                            ? null
                            : () => _splitSession(
                                sessionController,
                                sessionId,
                                defaultProfile,
                                TerminalSplitAxis.vertical,
                              ),
                        onToggleZoom: activeTab.effectivePanes.length < 2
                            ? null
                            : () {
                                _mutateState(() {
                                  _zoomedPaneSessionId =
                                      _zoomedPaneSessionId == sessionId
                                      ? null
                                      : sessionId;
                                });
                                _focusSession(sessionId);
                              },
                        onShowMenu: (position) {
                          final state = ref.read(sessionControllerProvider);
                          final tab = _tabForSession(state, sessionId);
                          if (tab == null) return;
                          unawaited(
                            _openTabContextMenu(
                              sessionController,
                              state,
                              tab,
                              position,
                              paneSessionId: sessionId,
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              )
            : null;

        return Listener(
          key: Key('shell-pane-$sessionId'),
          onPointerDown: (event) {
            activateForPointer(event);
            final frame = viewportController.frame;
            final shouldMiddlePaste =
                !_openAiSessions.contains(sessionId) &&
                frame.modes.mouseMode == 'off' &&
                (event.buttons & kMiddleMouseButton) != 0;
            if (shouldMiddlePaste &&
                !(_composerSessions[sessionId]?.enabled ?? false)) {
              unawaited(_pasteToSession(sessionId));
            }
          },
          child: ColoredBox(
            color: palette.panel,
            child: Stack(
              children: [
                // The hidden viewport remains the sole resize owner. In AI mode
                // its column count follows the measured chat output width.
                ExcludeFocus(
                  excluding: _openAiSessions.contains(sessionId),
                  child: ExcludeSemantics(
                    excluding: _openAiSessions.contains(sessionId),
                    child: IgnorePointer(
                      ignoring: _openAiSessions.contains(sessionId),
                      child: Column(
                        children: [
                          ?paneHeader,
                          // Mobile search owns space above the terminal. Its
                          // measured height also participates in PTY resizing,
                          // so even the first row of a short buffer is visible.
                          if (showSearch && inlineSearch)
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: context.usesMobileNavigation
                                    ? 0
                                    : 14,
                              ),
                              child: buildSearchBar(),
                            ),
                          if (pane.isExited &&
                              (context.usesMobileNavigation ||
                                  pane.profileSnapshot?.isSsh == true))
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight:
                                    constraints.maxHeight *
                                    (compactDisconnected ? .7 : .45),
                              ),
                              child: SingleChildScrollView(
                                child: MobileDisconnectedSessionNotice(
                                  key: Key(
                                    'mobile-disconnected-notice-$sessionId',
                                  ),
                                  sessionId: sessionId,
                                  compact:
                                      !context.usesMobileNavigation ||
                                      compactDisconnected,
                                  exitCode: pane.exitCode,
                                  reconnected:
                                      sessionState.liveReconnectionFor(
                                        sessionId,
                                      ) !=
                                      null,
                                  onReconnect:
                                      pane.profileSnapshot?.isSsh == true
                                      ? () => unawaited(
                                          _reconnectMobileSession(sessionId),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, terminalConstraints) {
                                final terminalSize = _terminalContentSizeFor(
                                  terminalConstraints,
                                  terminalViewportPadding,
                                );
                                final aiWidth =
                                    _openAiSessions.contains(sessionId) &&
                                        composerSession?.fullScreen != true &&
                                        !viewportController
                                            .frame
                                            .modes
                                            .alternateScreen
                                    ? _aiTerminalOutputWidths[sessionId]
                                    : null;
                                final viewportSize = aiWidth == null
                                    ? terminalSize
                                    : Size(
                                        aiWidth.clamp(1.0, terminalSize.width),
                                        terminalSize.height,
                                      );
                                final devicePixelRatio =
                                    MediaQuery.devicePixelRatioOf(context);
                                final scheduledSize =
                                    _scheduledViewportSizes[sessionId];
                                bool metricsAreCurrent() =>
                                    mounted &&
                                    _scheduledViewportSizes[sessionId] ==
                                        viewportSize &&
                                    _terminalViewportDevicePixelRatios[sessionId] ==
                                        devicePixelRatio;
                                if (scheduledSize != viewportSize ||
                                    _terminalViewportDevicePixelRatios[sessionId] !=
                                        devicePixelRatio) {
                                  _scheduledViewportSizes[sessionId] =
                                      viewportSize;
                                  _terminalViewportDevicePixelRatios[sessionId] =
                                      devicePixelRatio;
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (metricsAreCurrent()) {
                                      _mutateState(() {});
                                      _scheduleViewportResize(
                                        sessionController,
                                        sessionId,
                                        viewportSize,
                                        devicePixelRatio,
                                        immediate: !_committedViewportSizes
                                            .containsKey(sessionId),
                                      );
                                    }
                                  });
                                }
                                final attentionBurst =
                                    _osc1337AttentionBurstFor(
                                      context: context,
                                      sessionId: sessionId,
                                      viewportController: viewportController,
                                      viewportSize: terminalConstraints.biggest,
                                      contentPadding: terminalViewportPadding,
                                      palette: palette,
                                    );
                                void measureCell(Size cellSize) {
                                  if (!metricsAreCurrent()) {
                                    return;
                                  }
                                  if (_measuredTerminalCellSizes[sessionId] !=
                                      cellSize) {
                                    _mutateState(() {
                                      _measuredTerminalCellSizes[sessionId] =
                                          cellSize;
                                    });
                                  }
                                  _scheduleViewportResize(
                                    sessionController,
                                    sessionId,
                                    viewportSize,
                                    devicePixelRatio,
                                    immediate: true,
                                  );
                                }

                                Widget
                                buildNativeViewport() => TerminalViewport(
                                  key: _terminalViewportKey(
                                    activeTab.sessionId,
                                    sessionId,
                                  ),
                                  focusNode: focusNode,
                                  controller: viewportController,
                                  selectionController: selectionController,
                                  inputController: inputController,
                                  readOnly: sessionReadOnly,
                                  onPasteClipboard: () =>
                                      _pasteToSession(sessionId),
                                  contentPadding: terminalViewportPadding,
                                  onMeasuredCellSizeChanged: measureCell,
                                  colors: terminalColors,
                                  useFrameDefaultColors: false,
                                  font: effectiveTerminalFont,
                                  onScaleStart:
                                      defaultTargetPlatform ==
                                          TargetPlatform.iOS
                                      ? (details) => _startMobileTerminalPinch(
                                          sessionId,
                                          details,
                                        )
                                      : null,
                                  onScaleUpdate:
                                      defaultTargetPlatform ==
                                          TargetPlatform.iOS
                                      ? (details) => _updateMobileTerminalPinch(
                                          sessionId,
                                          details,
                                        )
                                      : null,
                                  onScaleEnd:
                                      defaultTargetPlatform ==
                                          TargetPlatform.iOS
                                      ? (details) => _endMobileTerminalPinch(
                                          sessionId,
                                          details,
                                        )
                                      : null,
                                  cursor:
                                      terminalConfig?.display.cursor ??
                                      const terminal.TerminalCursorConfig(),
                                  copyOnSelect:
                                      _clipboardConfig.copyOnSelect ||
                                      (terminalConfig
                                              ?.interaction
                                              .copyOnSelect ??
                                          false),
                                  altClickMovesCursor:
                                      terminalConfig
                                          ?.interaction
                                          .altClickMovesCursor ??
                                      true,
                                  optionDragMode:
                                      terminalConfig
                                          ?.interaction
                                          .optionDragMode ??
                                      terminal
                                          .TerminalOptionDragMode
                                          .blockSelection,
                                  searchMatches: _isSearchOpen
                                      ? _searchMatchesForSession(sessionId)
                                      : const <terminal.TerminalSearchMatch>[],
                                  activeSearchMatchIndex: _isSearchOpen
                                      ? _activeSearchMatchIndexForSession(
                                          sessionId,
                                        )
                                      : -1,
                                  searchHighlightStyle:
                                      terminal.TerminalSearchHighlightStyle(
                                        activeFill: palette.accent.withValues(
                                          alpha: 0.34,
                                        ),
                                        inactiveFill: palette.warning
                                            .withValues(alpha: 0.22),
                                        activeBorder: palette.accent.withValues(
                                          alpha: 0.82,
                                        ),
                                        radius: 3,
                                      ),
                                  graphicsCache: graphicsCache,
                                  onSaveGraphicImage: _saveTerminalGraphicImage,
                                  onCopyGraphicImage: _copyTerminalGraphicImage,
                                  benchmarkEventSink: ref.watch(
                                    terminalGraphicsTraceSinkProvider,
                                  ),
                                  graphicsDiagnosticSessionId: sessionId,
                                  onHostKeyEvent: onHostKeyEvent,
                                  onPointerDown: activateForPointer,
                                  onScrollLines: (delta) {
                                    ref
                                        .read(terminalRuntimeControllerProvider)
                                        .scrollViewport(sessionId, delta);
                                  },
                                  onScrollToOffset: (offset) {
                                    ref
                                        .read(terminalRuntimeControllerProvider)
                                        .scrollViewportTo(sessionId, offset);
                                  },
                                  onToggleBlock: (block) {
                                    selectionController.clear();
                                    ref
                                        .read(terminalRuntimeControllerProvider)
                                        .setBlockFolded(
                                          sessionId,
                                          block.id,
                                          folded: !block.folded,
                                        );
                                  },
                                  onDismissBlockRender: (block) {
                                    selectionController.clear();
                                    ref
                                        .read(terminalRuntimeControllerProvider)
                                        .setBlockRendered(
                                          sessionId,
                                          block.id,
                                          rendered: false,
                                        );
                                  },
                                  onActivateInlineButton: (button) {
                                    if (!isActive ||
                                        _openAiSessions.contains(sessionId) ||
                                        (button.kind ==
                                                terminal
                                                    .TerminalInlineButtonKind
                                                    .custom &&
                                            sessionReadOnly)) {
                                      return;
                                    }
                                    final activation = ref
                                        .read(terminalRuntimeControllerProvider)
                                        .activateItermButton(
                                          sessionId,
                                          button.id,
                                        );
                                    final text = activation.text;
                                    if (activation.activated &&
                                        activation.kind ==
                                            terminal
                                                .TerminalInlineButtonKind
                                                .copy &&
                                        text != null) {
                                      unawaited(ClipboardBridge.copy(text));
                                    }
                                  },
                                  inlineButtonEnabled: (button) {
                                    return isActive &&
                                        (button.kind ==
                                                terminal
                                                    .TerminalInlineButtonKind
                                                    .copy ||
                                            !sessionReadOnly);
                                  },
                                  semanticContextForRow: (row) {
                                    final revision = viewportController
                                        .frame
                                        .semanticSnapshotToken;
                                    final runtime = ref.read(
                                      terminalRuntimeControllerProvider,
                                    );
                                    final epoch = runtime.sessionEpochFor(
                                      sessionId,
                                    );
                                    if (revision == null || epoch == null) {
                                      return null;
                                    }
                                    final occurrence = runtime
                                        .occurrenceForFrameRow(
                                          sessionId,
                                          sessionEpoch: epoch,
                                          frameRevision: revision,
                                          viewportRow: row.index,
                                        );
                                    return occurrence == null
                                        ? null
                                        : terminal
                                              .TerminalSemanticContext.fromOccurrence(
                                            occurrence,
                                            frameRevision: revision,
                                            viewportRow: row.index,
                                          );
                                  },
                                  onOpenLinkTarget: (target) => unawaited(
                                    _openTerminalLinkTarget(sessionId, target),
                                  ),
                                  onLinkHoverChanged: (target) =>
                                      _handleTerminalLinkHover(
                                        sessionId,
                                        target,
                                      ),
                                  onLinkContextMenu: (target) =>
                                      _handleTerminalLinkContextMenu(
                                        sessionId,
                                        target,
                                      ),
                                );
                                return Stack(
                                  children: [
                                    Positioned.fill(
                                      child: composerSession == null
                                          ? buildNativeViewport()
                                          : CommandBlocksPane(
                                              key: ValueKey(
                                                'blocks-pane-$sessionId',
                                              ),
                                              session: composerSession,
                                              presentationVisible:
                                                  !_openAiSessions.contains(
                                                    sessionId,
                                                  ),
                                              viewport: viewportController,
                                              input: inputController,
                                              terminalFocus: focusNode,
                                              active: isActive,
                                              onAskAi: (block) => _openAi(
                                                sessionId,
                                                block: block,
                                              ),
                                              onAttachBlocks: (blocks) =>
                                                  _openAi(
                                                    sessionId,
                                                    blocks: blocks,
                                                  ),
                                              onAttachRange: (block) => _openAi(
                                                sessionId,
                                                range: block,
                                              ),
                                              font: effectiveTerminalFont,
                                              onMeasuredCellSizeChanged:
                                                  measureCell,
                                              onLinkContextMenu: (target) =>
                                                  unawaited(
                                                    _handleTerminalLinkContextMenu(
                                                      sessionId,
                                                      target,
                                                    ),
                                                  ),
                                              onOpenLinkTarget: (target) =>
                                                  unawaited(
                                                    _openTerminalLinkTarget(
                                                      sessionId,
                                                      target,
                                                    ),
                                                  ),
                                              child: buildNativeViewport(),
                                            ),
                                    ),
                                    if (!isActive && !hasHoveredLink)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: ColoredBox(
                                            key: Key(
                                              'shell-pane-dim-$sessionId',
                                            ),
                                            color: palette.inactiveScrim,
                                          ),
                                        ),
                                      ),
                                    ?attentionBurst,
                                    if (showSearch && !inlineSearch)
                                      Positioned(
                                        top: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .top,
                                        left: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .left,
                                        right: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .right,
                                        child: Align(
                                          alignment: Alignment.topRight,
                                          child: buildSearchBar(),
                                        ),
                                      ),

                                    if (isActive && annotations.isNotEmpty)
                                      Positioned(
                                        left: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .left,
                                        bottom: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .bottom,
                                        child: _TerminalAnnotationBadge(
                                          key: Key(
                                            'terminal-annotation-badge-$sessionId',
                                          ),
                                          count: annotations.length,
                                          palette: palette,
                                          onTap: () => _showShellSnackBar(
                                            annotations
                                                .map((entry) => entry.note)
                                                .join('\n'),
                                          ),
                                        ),
                                      ),
                                    if (isActive && _showLayoutCue)
                                      Positioned(
                                        top: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .top,
                                        right: _ShellScreenState
                                            ._terminalOverlayPadding
                                            .right,
                                        child: IgnorePointer(
                                          child: _ShellLayoutCue(
                                            title: _layoutCueTitle,
                                            palette: palette,
                                          ),
                                        ),
                                      ),
                                    // Split-pane focus stays in the terminal area;
                                    // no colored rail extends beside the composer.
                                    if (isActive && showsPaneHeader)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: palette.focusRing
                                                    .withValues(alpha: 0.78),
                                                width: 1.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (dropTarget != null)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: _TerminalPaneDropOverlay(
                                            target: dropTarget,
                                            palette: palette,
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                          if (composerSession != null)
                            Offstage(
                              offstage: _openAiSessions.contains(sessionId),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: constraints.maxHeight * .65,
                                ),
                                // The Composer uses the pane's actual height to
                                // select its inline or scrollable short layout.
                                // An outer scroll view would remove that bound.
                                child: Actions(
                                  actions: {
                                    EditableTextTapOutsideIntent:
                                        _PaneComposerTapOutsideAction(),
                                  },
                                  child: ComposerPane(
                                    key: ValueKey('composer-$sessionId'),
                                    session: composerSession,
                                    targetLabel: pane.executionTargetLabel,
                                    active:
                                        isActive &&
                                        !_manualInputBlocked(sessionId),
                                    available:
                                        !pane.isExited && !sessionReadOnly,
                                    onAskAi: (prompt) =>
                                        _openAi(sessionId, prompt: prompt),
                                    onOpenAi: () => _openAi(sessionId),
                                    onTerminalFocus: focusNode.requestFocus,
                                    terminalFocus: focusNode,
                                  ),
                                ),
                              ),
                            ),
                          if (!compactDisconnected) ?mobileControls,
                        ],
                      ),
                    ),
                  ),
                ),
                if (isActive || _openAiSessions.contains(sessionId))
                  Positioned.fill(
                    child: _aiOverlay(
                      sessionId,
                      palette,
                      paneContext: context,
                      targetLabel: pane.executionTargetLabel,
                      active: isActive && !readerController.blocksInput,
                      font: effectiveTerminalFont,
                      colors: terminalColors,
                      fullScreenTerminal:
                          composerSession?.fullScreen == true ||
                          viewportController.frame.modes.alternateScreen,
                      onShowEvidence: composerSession == null
                          ? null
                          : (reference) {
                              composerSession.blocks.refresh();
                              unawaited(
                                showAiEvidenceReader(
                                  context,
                                  controller: composerSession.blocks,
                                  reference: reference,
                                  sourceSessionId: sessionId,
                                  sourceLabel: pane.title,
                                  font: effectiveTerminalFont,
                                  onAttachRange: (block) =>
                                      _openAi(sessionId, range: block),
                                  onLinkContextMenu: (target) => unawaited(
                                    _handleTerminalLinkContextMenu(
                                      sessionId,
                                      target,
                                    ),
                                  ),
                                  onOpenLinkTarget: (target) => unawaited(
                                    _openTerminalLinkTarget(sessionId, target),
                                  ),
                                ).then((command) {
                                  if (command != null && mounted) {
                                    _reinputAiCommand(sessionId, command);
                                  }
                                }),
                              );
                            },
                      timelineBuilder:
                          composerSession != null &&
                              (composerSession.enabled || pane.isExited) &&
                              !viewportController.frame.modes.alternateScreen &&
                              viewportController.frame.modes.mouseMode == 'off'
                          ? (items, scroll, followTail) {
                              Widget buildTimeline(
                                List<terminal.CommandBlockTimelineItem> merged,
                              ) {
                                final action = _humanRunningAction(sessionId);
                                final taskId = _aiFor(sessionId).taskId;
                                final epoch = _manualInputEpoch(sessionId);
                                final humanEpoch = _aiFor(
                                  sessionId,
                                ).humanInputEpoch;
                                final live =
                                    action != null &&
                                    _humanBlockInputAllowed(
                                      sessionId,
                                      taskId,
                                      action,
                                      epoch,
                                    );
                                final commandInput = !live
                                    ? null
                                    : TerminalInputController(
                                        sessionId: sessionId,
                                        runtime: ref.read(
                                          terminalRuntimeControllerProvider,
                                        ),
                                        readFrame: () =>
                                            viewportController.frame,
                                        emulation:
                                            terminalConfig?.emulation ??
                                            terminal.TerminalEmulation.xterm256,
                                        readSelection: () => '',
                                        copySelection: (text) =>
                                            ClipboardBridge.copyWithFeedback(
                                              context,
                                              text,
                                            ),
                                        readClipboard: ClipboardBridge.paste,
                                        readOnly: () =>
                                            _aiFor(sessionId).humanInputEpoch !=
                                                humanEpoch ||
                                            !_humanBlockInputAllowed(
                                              sessionId,
                                              taskId,
                                              action,
                                              epoch,
                                            ),
                                      );
                                return terminal.TerminalCommandBlocksView(
                                  controller: composerSession.blocks,
                                  timeline: merged,
                                  scrollController: scroll,
                                  followTail: followTail,
                                  showToolbar: false,
                                  liveInput: commandInput,
                                  liveFocus: live
                                      ? composerSession.runningFocus
                                      : null,
                                  liveFocusSource: composerSession.draftFocus,
                                  liveModes: viewportController.frame.modes,
                                  onReturnToInput:
                                      composerSession.draftFocus.requestFocus,
                                  chinese:
                                      Localizations.localeOf(
                                        context,
                                      ).languageCode ==
                                      'zh',
                                  font: effectiveTerminalFont,
                                  onAskAi: (block) =>
                                      _openAi(sessionId, block: block),
                                  onAttachBlocks: (blocks) =>
                                      _openAi(sessionId, blocks: blocks),
                                  onAttachRange: (block) =>
                                      _openAi(sessionId, range: block),
                                  onLinkContextMenu: (target) => unawaited(
                                    _handleTerminalLinkContextMenu(
                                      sessionId,
                                      target,
                                    ),
                                  ),
                                  onOpenLinkTarget: (target) => unawaited(
                                    _openTerminalLinkTarget(sessionId, target),
                                  ),
                                  onReinput: (command) =>
                                      _reinputAiCommand(sessionId, command),
                                );
                              }

                              return UnifiedTerminalTimeline(
                                controller: composerSession.blocks,
                                taskId: _aiFor(sessionId).taskId,
                                sourceSessionId: sessionId,
                                items: items,
                                builder: buildTimeline,
                              );
                            }
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    return CommandBlockReaderHost(
      key: ValueKey('reader-host-$sessionId'),
      controller: readerController,
      sourceLabel: pane.title,
      sourceDetails: sessionId,
      active: isActive,
      enabled:
          defaultTargetPlatform != TargetPlatform.iOS &&
          defaultTargetPlatform != TargetPlatform.android,
      geometryChanges: viewportController,
      geometryIsFixed: () =>
          viewportController.frame.modes.alternateScreen ||
          composerSession?.fullScreen == true,
      child: paneView,
    );
  }

  Widget? _osc1337AttentionBurstFor({
    required BuildContext context,
    required String sessionId,
    required TerminalViewportController viewportController,
    required Size viewportSize,
    required EdgeInsets contentPadding,
    required AppThemeTokens palette,
  }) {
    final serial = _osc1337FireworksSerials[sessionId];
    final cellSize = _measuredTerminalCellSizes[sessionId];
    final frame = viewportController.frame;
    if (serial == null ||
        cellSize == null ||
        !cellSize.width.isFinite ||
        !cellSize.height.isFinite ||
        cellSize.width <= 0 ||
        cellSize.height <= 0 ||
        !viewportSize.width.isFinite ||
        !viewportSize.height.isFinite ||
        viewportSize.isEmpty ||
        frame.scrollbackOffset != 0 ||
        frame.viewportRows <= 0 ||
        frame.viewportCols <= 0) {
      return null;
    }

    const preferredExtent = 76.0;
    final extent = math.min(
      preferredExtent,
      math.min(viewportSize.width, viewportSize.height),
    );
    if (extent <= 0) {
      return null;
    }
    final cursorRow = frame.cursor.row.clamp(0, frame.viewportRows - 1);
    final cursorCol = frame.cursor.col.clamp(0, frame.viewportCols - 1);
    final rawCenter = Offset(
      contentPadding.left + (cursorCol + 0.5) * cellSize.width,
      contentPadding.top + (cursorRow + 0.5) * cellSize.height,
    );
    final center = Offset(
      rawCenter.dx.clamp(extent / 2, viewportSize.width - extent / 2),
      rawCenter.dy.clamp(extent / 2, viewportSize.height - extent / 2),
    );
    final reduceMotion =
        !ref.read(shellAnimationsEnabledProvider) ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

    return Positioned(
      key: Key('osc1337-fireworks-$sessionId'),
      left: center.dx - extent / 2,
      top: center.dy - extent / 2,
      width: extent,
      height: extent,
      child: _TerminalAttentionBurst(
        key: ValueKey<String>('osc1337-fireworks-$sessionId-$serial'),
        animate: !reduceMotion,
        colors: <Color>[palette.accent, palette.warning, palette.success],
      ),
    );
  }

  double _constrainedPaneSplitRatio(
    SessionController sessionController,
    TerminalPaneLayoutNode node,
    double requestedRatio,
  ) {
    final axis = node.splitAxis;
    final first = node.first;
    final second = node.second;
    if (axis == null || first == null || second == null) {
      return requestedRatio;
    }

    final firstSize = _paneLayoutPrimaryCells(sessionController, first, axis);
    final secondSize = _paneLayoutPrimaryCells(sessionController, second, axis);
    final totalSize = firstSize + secondSize;
    final minimumSize = _minimumPanePrimaryCells(axis);
    if (totalSize <= 0 || totalSize < minimumSize * 2) {
      return node.ratio;
    }

    final lowerBound = minimumSize / totalSize;
    final upperBound = 1 - lowerBound;
    if (lowerBound >= upperBound) {
      return node.ratio;
    }
    return requestedRatio.clamp(lowerBound, upperBound);
  }

  int _paneLayoutPrimaryCells(
    SessionController sessionController,
    TerminalPaneLayoutNode node,
    TerminalSplitAxis axis,
  ) {
    if (node.isLeaf) {
      final frame = sessionController
          .existingViewportFor(node.pane!.sessionId)
          ?.frame;
      if (frame == null) return 0;
      return axis == TerminalSplitAxis.horizontal
          ? frame.viewportCols
          : frame.viewportRows;
    }

    final firstSize = _paneLayoutPrimaryCells(
      sessionController,
      node.first!,
      axis,
    );
    final secondSize = _paneLayoutPrimaryCells(
      sessionController,
      node.second!,
      axis,
    );
    if (node.splitAxis == axis) {
      return firstSize + secondSize;
    }
    return math.max(firstSize, secondSize);
  }

  void _handleTerminalLinkHover(
    String sessionId,
    terminal.TerminalLinkTarget? target,
  ) {
    final previous = _hoveredTerminalLink;
    if (previous?.uri == target?.uri &&
        previous?.visibleText == target?.visibleText &&
        previous?.explicitHyperlink == target?.explicitHyperlink &&
        _hoveredTerminalLinkSessionId == (target == null ? null : sessionId)) {
      return;
    }
    if (!mounted) {
      return;
    }
    _mutateState(() {
      _hoveredTerminalLink = target;
      _hoveredTerminalLinkSessionId = target == null ? null : sessionId;
    });
  }

  bool _sessionIsInMultiPaneTab(String sessionId) {
    final tab = _tabForSession(ref.read(sessionControllerProvider), sessionId);
    return tab != null && tab.effectivePanes.length > 1;
  }

  String _terminalPaneContextLine(String sessionId) {
    final state = ref.read(sessionControllerProvider);
    final pane = _paneForSession(state, sessionId);
    final paneState =
        (state.activeSessionId == sessionId
                ? context.l10n.activePane
                : context.l10n.inactivePane)
            .toLowerCase();
    return pane == null
        ? context.l10n.paneContextUntitled(sessionId, paneState)
        : context.l10n.paneContextTitled(pane.title, sessionId, paneState);
  }

  bool _terminalFileSourceIsCurrent(
    String sessionId,
    int epoch, {
    String? contextId,
  }) {
    if (!mounted) return false;
    final runtime = ref.read(terminalRuntimeControllerProvider);
    final pane = _paneForSession(
      ref.read(sessionControllerProvider),
      sessionId,
    );
    return runtime.hasSession(sessionId) &&
        runtime.sessionEpochFor(sessionId) == epoch &&
        pane != null &&
        !pane.isExited &&
        (contextId == null ||
            contextId == (pane.shellIntegration.contextId ?? 'root'));
  }

  bool _terminalFileOccurrenceIsCurrent(
    terminal.TerminalSemanticContext provenance,
  ) {
    final runtime = ref.read(terminalRuntimeControllerProvider);
    final revision = provenance.frameRevision;
    final row = provenance.viewportRow;
    if ((revision == null) != (row == null)) return false;
    final occurrence = revision != null && row != null
        ? runtime.occurrenceForFrameRow(
            provenance.sessionId,
            sessionEpoch: provenance.sessionEpoch,
            frameRevision: revision,
            viewportRow: row,
          )
        : _composerSessions[provenance.sessionId]?.blocks.occurrenceForId(
            provenance.occurrenceId,
          );
    return occurrence != null &&
        occurrence.id == provenance.occurrenceId &&
        occurrence.scope.sessionId == provenance.sessionId &&
        occurrence.scope.sessionEpoch == provenance.sessionEpoch &&
        occurrence.cwd == provenance.cwd &&
        occurrence.contextId == provenance.contextId &&
        occurrence.shellHostname == provenance.shellHostname &&
        occurrence.sftpContextId == provenance.sftpContextId &&
        _terminalFileSourceIsCurrent(
          provenance.sessionId,
          provenance.sessionEpoch,
          contextId: provenance.contextId ?? 'root',
        );
  }

  Future<void> _openTerminalLinkTarget(
    String sessionId,
    terminal.TerminalLinkTarget target,
  ) async {
    var fileTarget = target.fileTarget;
    final uri = Uri.tryParse(target.uri);
    final provenance = target.semanticContext;
    if (fileTarget == null && uri?.scheme == 'file' && provenance == null) {
      _showShellSnackBar(context.l10n.blockedFileLink);
      return;
    }
    if (fileTarget == null && uri?.scheme == 'file' && provenance != null) {
      final scope = ref
          .read(terminalRuntimeControllerProvider)
          .commandOccurrenceScopeFor(sessionId);
      final authority = uri!.host.toLowerCase();
      // Keep URI authority: a different host must never be silently rebound to
      // the current SFTP endpoint (or interpreted as a local file).
      final allowedHosts = <String>{
        '',
        'localhost',
        if (scope?.transport.host case final host?) host.toLowerCase(),
        if (provenance.shellHostname case final host?) host.toLowerCase(),
      };
      if (!allowedHosts.contains(authority) ||
          uri.hasQuery ||
          uri.hasPort ||
          uri.hasFragment ||
          uri.userInfo.isNotEmpty) {
        _showShellSnackBar(context.l10n.blockedFileLink);
        return;
      }
      fileTarget = terminal.TerminalSemanticFileTarget(
        path: uri.path,
        context: provenance,
      );
    }
    if (fileTarget == null) {
      await _openTerminalLink(target.uri, sourceSessionId: sessionId);
      return;
    }
    final evidence = fileTarget.context;
    final runtime = ref.read(terminalRuntimeControllerProvider);
    final scope = runtime.commandOccurrenceScopeFor(sessionId);
    final state = ref.read(sessionControllerProvider);
    final pane = _paneForSession(state, sessionId);
    final remote = _sftpTargetFor(state, sessionId);
    if (scope == null ||
        pane == null ||
        evidence.sessionId != sessionId ||
        !_terminalFileOccurrenceIsCurrent(evidence)) {
      _showShellSnackBar(context.l10n.blockedFileLink);
      return;
    }
    final localHost = Platform.localHostname.toLowerCase();
    final location = resolveTerminalFileLocation(
      target: fileTarget,
      scope: scope,
      activeContextId: pane.shellIntegration.contextId ?? 'root',
      hasRemoteRoute: remote != null,
      remoteHost: remote?.host,
      remoteContextId: remote?.contextId,
      localHostnames: {
        'localhost',
        '127.0.0.1',
        '::1',
        localHost,
        '$localHost.local',
      },
    );
    if (location == null || (!location.remote && Platform.isWindows)) {
      _showShellSnackBar(context.l10n.blockedFileLink);
      return;
    }
    if (location.remote) {
      if (_terminalFileOccurrenceIsCurrent(evidence)) {
        _openSftpFileLocation(remote!, location);
      }
      return;
    }
    if (!await _confirmOpenFileLink(
      location.localUri,
      sourceSessionId: sessionId,
    )) {
      return;
    }
    if (!mounted) return;
    if (!_terminalFileOccurrenceIsCurrent(evidence)) {
      _showShellSnackBar(context.l10n.blockedFileLink);
      return;
    }
    try {
      await ref.read(shellExternalUrlOpenerProvider)(location.localUri);
    } on Object {
      if (mounted) _showShellSnackBar(context.l10n.couldNotOpenLink);
    }
  }

  Future<void> _saveTerminalGraphicImage(
    terminal.TerminalGraphicImage image,
  ) async {
    final message = await saveTerminalGraphicImage(
      image,
      chooseLocation: (name) =>
          WindowBridge.chooseFileDownloadLocation(suggestedName: name),
      write: ref.read(shellFileDownloadWriterProvider),
      l10n: context.l10n,
    );
    if (mounted && message != null) {
      _showShellSnackBar(
        message,
        kind: message == context.l10n.savedImage
            ? AppNoticeKind.success
            : AppNoticeKind.failure,
      );
    }
  }

  Future<void> _copyTerminalGraphicImage(
    terminal.TerminalGraphicImage image,
  ) async {
    final message = await copyTerminalGraphicImage(image, l10n: context.l10n);
    if (!mounted) return;
    _showShellSnackBar(
      message,
      kind: message == context.l10n.copiedImage
          ? AppNoticeKind.success
          : AppNoticeKind.failure,
    );
  }

  Future<void> _handleTerminalLinkContextMenu(
    String sessionId,
    terminal.TerminalLinkTarget target,
  ) async {
    final l10n = context.l10n;
    if (!mounted) {
      return;
    }
    final overlay = Navigator.of(context).overlay?.context.findRenderObject();
    if (overlay is! RenderBox) {
      return;
    }
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(target.globalPosition.dx, target.globalPosition.dy, 1, 1),
      Offset.zero & overlay.size,
    );
    final action = await showMenu<_TerminalLinkMenuAction>(
      context: context,
      popUpAnimationStyle: appDialogAnimation(context),
      position: position,
      items: [
        PopupMenuItem(
          value: _TerminalLinkMenuAction.open,
          child: Text(context.l10n.openLink),
        ),
        PopupMenuItem(
          value: _TerminalLinkMenuAction.copy,
          child: Text(context.l10n.copyLink),
        ),
        PopupMenuItem(
          value: _TerminalLinkMenuAction.copyText,
          enabled: target.visibleText?.trim().isNotEmpty ?? false,
          child: Text(context.l10n.copyLinkText),
        ),
        PopupMenuItem(
          value: _TerminalLinkMenuAction.inspect,
          child: Text(context.l10n.showTarget),
        ),
      ],
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case _TerminalLinkMenuAction.open:
        await _openTerminalLinkTarget(sessionId, target);
      case _TerminalLinkMenuAction.copy:
        await ClipboardBridge.copy(target.uri);
        _showShellSnackBar(l10n.copiedLinkTarget, kind: AppNoticeKind.success);
      case _TerminalLinkMenuAction.copyText:
        final text = target.visibleText?.trim();
        if (text == null || text.isEmpty) {
          return;
        }
        await ClipboardBridge.copy(text);
        _showShellSnackBar(l10n.copiedLinkText, kind: AppNoticeKind.success);
      case _TerminalLinkMenuAction.inspect:
        _showShellSnackBar(
          _terminalLinkInspectionMessage(target),
          kind: AppNoticeKind.information,
        );
    }
  }

  Future<void> _openTerminalLink(
    String url, {
    String? sourceSessionId,
    bool filePermissionGranted = false,
  }) async {
    final l10n = context.l10n;
    final normalized = url.trim();
    final uri = Uri.tryParse(normalized);
    final scheme = uri?.scheme.toLowerCase();
    if (uri == null ||
        scheme == null ||
        !const <String>{'http', 'https', 'file'}.contains(scheme) ||
        ((scheme == 'http' || scheme == 'https') && uri.host.isEmpty) ||
        (scheme == 'file' &&
            (uri.host.isNotEmpty || uri.path.isEmpty || uri.path == '/'))) {
      _showShellSnackBar(
        l10n.blockedLinkScheme(
          scheme == null || scheme.isEmpty ? l10n.unknown : scheme,
        ),
      );
      return;
    }
    final runtime = ref.read(terminalRuntimeControllerProvider);
    final sourceEpoch = sourceSessionId == null
        ? null
        : runtime.sessionEpochFor(sourceSessionId);
    bool sourceStillLocal() {
      if (sourceSessionId == null ||
          sourceEpoch == null ||
          !_terminalFileSourceIsCurrent(sourceSessionId, sourceEpoch)) {
        return false;
      }
      final scope = runtime.commandOccurrenceScopeFor(sourceSessionId);
      final state = ref.read(sessionControllerProvider);
      final pane = _paneForSession(state, sourceSessionId);
      return scope?.transport.kind == terminal.CommandTransportKind.local &&
          _sftpTargetFor(state, sourceSessionId) == null &&
          !_shellHostIsRemote(pane?.shellIntegration.hostname);
    }

    if (scheme == 'file' && !sourceStillLocal()) {
      _showShellSnackBar(l10n.blockedFileLink);
      return;
    }
    if (scheme == 'file' &&
        !filePermissionGranted &&
        !await _confirmOpenFileLink(
          normalized,
          sourceSessionId: sourceSessionId,
        )) {
      _showShellSnackBar(l10n.blockedFileLink);
      return;
    }
    if (!mounted || (scheme == 'file' && !sourceStillLocal())) {
      if (mounted) _showShellSnackBar(l10n.blockedFileLink);
      return;
    }
    try {
      await ref.read(shellExternalUrlOpenerProvider)(normalized);
    } on PlatformException catch (error) {
      final message = error.message?.trim();
      _showShellSnackBar(
        message == null || message.isEmpty
            ? l10n.couldNotOpenLink
            : l10n.couldNotOpenLinkDetails(message),
      );
    }
  }

  Future<bool> _confirmOpenFileLink(
    String url, {
    String? sourceSessionId,
  }) async {
    if (!mounted) {
      return false;
    }
    final sourceContext =
        sourceSessionId != null && _sessionIsInMultiPaneTab(sourceSessionId)
        ? _terminalPaneContextLine(sourceSessionId)
        : null;
    final result = await showDialog<bool>(
      context: context,
      animationStyle: appDialogAnimation(context),
      builder: (context) {
        return AlertDialog(
          title: Text(context.l10n.openLocalFileLinkQuestion),
          content: SelectableText(
            [
              context.l10n.terminalRequestsLocalFile,
              if (sourceContext != null)
                context.l10n.sourceValue(sourceContext),
              '',
              url,
            ].join('\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(context.l10n.deny),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.l10n.open),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  String _terminalLinkInspectionMessage(terminal.TerminalLinkTarget target) {
    final visibleText = target.visibleText?.trim();
    if (target.hasMismatchedVisibleText &&
        visibleText != null &&
        visibleText.isNotEmpty) {
      return context.l10n.linkTextOpensTarget(visibleText, target.uri);
    }
    return context.l10n.linkTargetValue(target.uri);
  }

  List<_TerminalPaneHeaderIndicator> _paneHeaderIndicatorsFor(
    TerminalPane pane, {
    required bool readOnly,
  }) {
    final indicators = <_TerminalPaneHeaderIndicator>[];
    final contextLine = _terminalPaneContextLine(pane.sessionId);
    final focusLine = _sessionNeedsFocus(pane.sessionId)
        ? context.l10n.clickToFocusPane
        : null;
    void addStateIndicator({
      required String kind,
      required String label,
      required String tooltip,
      required IconData icon,
    }) {
      indicators.add(
        _TerminalPaneHeaderIndicator(
          kind: kind,
          label: label,
          tooltip: [contextLine, tooltip, ?focusLine].join('\n'),
          icon: icon,
        ),
      );
    }

    final hostname = pane.shellIntegration.hostname?.trim();
    final username = pane.shellIntegration.username?.trim();
    if (_shellHostIsRemote(hostname)) {
      indicators.add(
        _TerminalPaneHeaderIndicator(
          kind: 'remote',
          label: 'REMOTE ${_shortStatusValue(hostname!, max: 14)}',
          tooltip: [
            contextLine,
            context.l10n.remoteContextReported,
            context.l10n.hostValue(hostname),
            if (username != null && username.isNotEmpty)
              context.l10n.userValue(username),
            context.l10n.localFileActionsDisabledRemote,
            ?focusLine,
          ].join('\n'),
          icon: Icons.cloud_outlined,
        ),
      );
    }

    final progressItems = _shellPaneActiveProgressItems(pane);
    if (progressItems.isNotEmpty) {
      final primaryProgress = _shellPanePrimaryProgress(pane)!;
      indicators.add(
        _TerminalPaneHeaderIndicator(
          kind: 'progress',
          label: _shortStatusValue(primaryProgress.displayLabel, max: 16),
          tooltip: progressItems.length == 1
              ? [
                  contextLine,
                  _progressStatusTooltip(primaryProgress),
                  ?focusLine,
                ].join('\n')
              : [
                  contextLine,
                  context.l10n.terminalProgressInPane,
                  for (final progress in progressItems)
                    '${progress.displayLabel}: ${_progressStatusTooltip(progress)}',
                  ?focusLine,
                ].join('\n'),
          icon: Icons.timelapse_rounded,
        ),
      );
    }

    final notification = pane.recentNotifications.isEmpty
        ? null
        : pane.recentNotifications.first;
    if (notification != null) {
      indicators.add(
        _TerminalPaneHeaderIndicator(
          kind: 'notification',
          label:
              'NOTIFY ${_shortStatusValue(notification.title, max: 12)}'
              '${notification.count > 1 ? ' x${notification.count}' : ''}',
          tooltip: [
            contextLine,
            _notificationStatusTooltip(notification),
            ?focusLine,
          ].join('\n'),
          icon: Icons.notifications_none_rounded,
        ),
      );
    }

    final badge = pane.oscBadge?.trim();
    if (badge != null && badge.isNotEmpty) {
      indicators.add(
        _TerminalPaneHeaderIndicator(
          kind: 'badge',
          label: 'BADGE ${_shortStatusValue(badge, max: 12)}',
          tooltip: [
            contextLine,
            context.l10n.osc1337BadgeValue(badge),
            ?focusLine,
          ].join('\n'),
          icon: Icons.badge_outlined,
        ),
      );
    }

    if (readOnly) {
      addStateIndicator(
        kind: 'read-only',
        label: context.l10n.terminalModeReadOnly,
        tooltip: context.l10n.readOnlyPaneActive,
        icon: Icons.lock_outline_rounded,
      );
    }
    return indicators;
  }
}

class _TerminalAttentionBurst extends StatefulWidget {
  const _TerminalAttentionBurst({
    super.key,
    required this.animate,
    required this.colors,
  });

  final bool animate;
  final List<Color> colors;

  @override
  State<_TerminalAttentionBurst> createState() =>
      _TerminalAttentionBurstState();
}

class _TerminalAttentionBurstState extends State<_TerminalAttentionBurst>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 400),
      );
      unawaited(_controller!.forward());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return IgnorePointer(
      child: Semantics(
        container: true,
        liveRegion: true,
        label: context.l10n.terminalRequestedAttention,
        child: RepaintBoundary(
          child: controller == null
              ? CustomPaint(
                  painter: _TerminalAttentionBurstPainter(
                    progress: 0.58,
                    colors: widget.colors,
                    staticFallback: true,
                  ),
                )
              : AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) => CustomPaint(
                    painter: _TerminalAttentionBurstPainter(
                      progress: controller.value,
                      colors: widget.colors,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _TerminalAttentionBurstPainter extends CustomPainter {
  const _TerminalAttentionBurstPainter({
    required this.progress,
    required this.colors,
    this.staticFallback = false,
  });

  final double progress;
  final List<Color> colors;
  final bool staticFallback;

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty || size.isEmpty) {
      return;
    }
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final opacity = staticFallback
        ? 0.88
        : (1 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = colors.first.withValues(alpha: opacity * 0.86);
    canvas.drawCircle(center, 7 + 20 * eased, ringPaint);

    for (var index = 0; index < 12; index += 1) {
      final angle = (math.pi * 2 * index / 12) - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final innerRadius = 9 + 7 * eased;
      final outerRadius = 15 + (index.isEven ? 17 : 12) * eased;
      final color = colors[index % colors.length].withValues(
        alpha: opacity * (index.isEven ? 0.95 : 0.72),
      );
      final rayPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = index.isEven ? 2.2 : 1.5
        ..color = color;
      canvas.drawLine(
        center + direction * innerRadius,
        center + direction * outerRadius,
        rayPaint,
      );
      canvas.drawCircle(
        center + direction * (outerRadius + 2.5),
        index.isEven ? 2.2 : 1.5,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_TerminalAttentionBurstPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.staticFallback != staticFallback ||
        !listEquals(oldDelegate.colors, colors);
  }
}

class _ShellPaneDragStartRegion extends StatelessWidget {
  const _ShellPaneDragStartRegion({
    super.key,
    required this.data,
    required this.palette,
    required this.onStarted,
    required this.onUpdated,
    required this.onEnded,
    required this.onTap,
    required this.child,
  });

  final _ShellSessionDragData data;
  final AppThemeTokens palette;
  final ValueChanged<_ShellSessionDragData> onStarted;
  final void Function(_ShellSessionDragData data, Offset globalPosition)
  onUpdated;
  final ValueChanged<_ShellSessionDragData> onEnded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final source = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    );
    final feedback = Material(
      type: MaterialType.transparency,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.panelElevated,
            borderRadius: BorderRadius.circular(palette.radius.sm),
            border: Border.all(color: palette.focusRing),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.terminal_rounded,
                  size: 14,
                  color: palette.textMuted,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    data.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final draggable = switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS => LongPressDraggable<_ShellSessionDragData>(
        data: data,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        maxSimultaneousDrags: 1,
        feedback: feedback,
        childWhenDragging: Opacity(opacity: 0.38, child: source),
        onDragStarted: () => onStarted(data),
        onDragUpdate: (details) => onUpdated(data, details.globalPosition),
        onDragEnd: (_) => onEnded(data),
        child: source,
      ),
      TargetPlatform.fuchsia ||
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => Draggable<_ShellSessionDragData>(
        data: data,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        maxSimultaneousDrags: 1,
        feedback: feedback,
        childWhenDragging: Opacity(opacity: 0.38, child: source),
        onDragStarted: () => onStarted(data),
        onDragUpdate: (details) => onUpdated(data, details.globalPosition),
        onDragEnd: (_) => onEnded(data),
        child: source,
      ),
    };
    return Semantics(
      label: context.l10n.dragPaneToSplit(data.title),
      button: true,
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: draggable),
    );
  }
}

class _TerminalPaneDropOverlay extends StatelessWidget {
  const _TerminalPaneDropOverlay({required this.target, required this.palette});

  final _ShellPaneDropTarget target;
  final AppThemeTokens palette;

  @override
  Widget build(BuildContext context) {
    final horizontal = target.axis == TerminalSplitAxis.horizontal;
    final alignment = switch (target.edge) {
      _ShellPaneDropEdge.left => Alignment.centerLeft,
      _ShellPaneDropEdge.right => Alignment.centerRight,
      _ShellPaneDropEdge.top => Alignment.topCenter,
      _ShellPaneDropEdge.bottom => Alignment.bottomCenter,
    };
    final icon = switch (target.edge) {
      _ShellPaneDropEdge.left => Icons.arrow_back_rounded,
      _ShellPaneDropEdge.right => Icons.arrow_forward_rounded,
      _ShellPaneDropEdge.top => Icons.arrow_upward_rounded,
      _ShellPaneDropEdge.bottom => Icons.arrow_downward_rounded,
    };
    final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations;
    final placeholderFill = Color.alphaBlend(
      palette.focusRing.withValues(alpha: 0.06),
      palette.panelElevated,
    ).withValues(alpha: 0.78);
    final placeholderBorder = Color.alphaBlend(
      palette.focusRing.withValues(alpha: 0.22),
      palette.borderStrong,
    ).withValues(alpha: 0.78);
    final labelSurface = Color.alphaBlend(
      palette.focusRing.withValues(alpha: 0.04),
      palette.overlay,
    ).withValues(alpha: 0.96);
    return Semantics(
      liveRegion: true,
      label: context.l10n.dropToTarget(target.label.toLowerCase()),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: palette.borderStrong.withValues(alpha: 0.46),
                ),
              ),
            ),
          ),
          Align(
            alignment: alignment,
            child: FractionallySizedBox(
              widthFactor: horizontal ? 0.5 : 1,
              heightFactor: horizontal ? 1 : 0.5,
              child: AnimatedContainer(
                key: Key(
                  'shell-pane-drop-${target.edge.name}-${target.sessionId}',
                ),
                duration: disableAnimations == true
                    ? Duration.zero
                    : const Duration(milliseconds: 120),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: placeholderFill,
                  border: Border.all(color: placeholderBorder, width: 1.5),
                ),
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: labelSurface,
                      borderRadius: BorderRadius.circular(palette.radius.sm),
                      border: Border.all(
                        color: palette.borderStrong.withValues(alpha: 0.72),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 15, color: palette.focusRing),
                          const SizedBox(width: 6),
                          Text(
                            target.label,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TerminalPaneHeaderIndicator {
  const _TerminalPaneHeaderIndicator({
    required this.kind,
    required this.label,
    required this.tooltip,
    required this.icon,
  });

  final String kind;
  final String label;
  final String tooltip;
  final IconData icon;
}

class _TerminalPaneHeader extends StatelessWidget {
  const _TerminalPaneHeader({
    super.key,
    required this.palette,
    required this.sessionId,
    required this.title,
    required this.paneNumber,
    required this.subtitle,
    required this.isActive,
    required this.isZoomed,
    required this.canZoom,
    required this.indicators,
    required this.onActivate,
    required this.dragData,
    required this.onDragStarted,
    required this.onDragUpdated,
    required this.onDragEnded,
    required this.splitRightTooltip,
    required this.onSplitRight,
    required this.splitDownTooltip,
    required this.onSplitDown,
    required this.onToggleZoom,
    required this.onShowMenu,
  });

  final AppThemeTokens palette;
  final String sessionId;
  final String title;
  final int paneNumber;
  final String subtitle;
  final bool isActive;
  final bool isZoomed;
  final bool canZoom;
  final List<_TerminalPaneHeaderIndicator> indicators;
  final VoidCallback onActivate;
  final _ShellSessionDragData dragData;
  final ValueChanged<_ShellSessionDragData> onDragStarted;
  final void Function(_ShellSessionDragData data, Offset globalPosition)
  onDragUpdated;
  final ValueChanged<_ShellSessionDragData> onDragEnded;
  final String splitRightTooltip;
  final VoidCallback? onSplitRight;
  final String splitDownTooltip;
  final VoidCallback? onSplitDown;
  final VoidCallback? onToggleZoom;
  final ValueChanged<Offset> onShowMenu;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final foregroundColor = isActive ? palette.textPrimary : palette.textMuted;
    final metadataColor = isActive ? palette.textMuted : palette.textSubtle;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isActive
            ? palette.panelElevated.withValues(alpha: 0.88)
            : palette.chrome.withValues(alpha: 0.62),
        border: Border(
          bottom: BorderSide(
            color: isActive
                ? palette.focusRing.withValues(alpha: 0.36)
                : palette.border,
          ),
        ),
      ),
      child: SizedBox(
        height: isIos ? 44 : 32,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8, end: 5),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 230;
              final showPaneNumber = constraints.maxWidth >= 104;
              final showSplitActions = !compact;
              final showIndicators = constraints.maxWidth >= 110;
              final showZoomAction = constraints.maxWidth >= 160;
              final showMoreAction = constraints.maxWidth >= 48;
              final actions = <Widget>[
                if (isActive && showSplitActions) ...[
                  _TerminalPaneHeaderAction(
                    buttonKey: Key('shell-pane-action-split-right-$sessionId'),
                    tooltip: splitRightTooltip,
                    icon: Icons.vertical_split_rounded,
                    palette: palette,
                    onPressed: onSplitRight,
                  ),
                  _TerminalPaneHeaderAction(
                    buttonKey: Key('shell-pane-action-split-down-$sessionId'),
                    tooltip: splitDownTooltip,
                    icon: Icons.horizontal_split_rounded,
                    palette: palette,
                    onPressed: onSplitDown,
                  ),
                ],
                if (isActive && showZoomAction)
                  _TerminalPaneHeaderAction(
                    buttonKey: Key('shell-pane-action-zoom-$sessionId'),
                    tooltip: isZoomed
                        ? context.l10n.unzoomPane
                        : context.l10n.zoomPane,
                    icon: isZoomed
                        ? Icons.close_fullscreen_rounded
                        : Icons.open_in_full_rounded,
                    palette: palette,
                    onPressed: canZoom ? onToggleZoom : null,
                    selected: isZoomed,
                  ),
                if (showMoreAction)
                  Builder(
                    builder: (buttonContext) => _TerminalPaneHeaderAction(
                      buttonKey: Key('shell-pane-action-more-$sessionId'),
                      tooltip: context.l10n.moreActionsFor(
                        '$title · $subtitle',
                      ),
                      icon: Icons.more_horiz_rounded,
                      palette: palette,
                      onPressed: () {
                        final box =
                            buttonContext.findRenderObject()! as RenderBox;
                        onShowMenu(
                          box.localToGlobal(Offset(0, box.size.height)),
                        );
                      },
                    ),
                  ),
              ];
              return Row(
                children: [
                  Expanded(
                    child: _ShellPaneDragStartRegion(
                      key: Key('shell-pane-drag-$sessionId'),
                      data: dragData,
                      palette: palette,
                      onStarted: onDragStarted,
                      onUpdated: onDragUpdated,
                      onEnded: onDragEnded,
                      onTap: onActivate,
                      child: Row(
                        children: [
                          if (showPaneNumber) ...[
                            Tooltip(
                              message: subtitle,
                              child: Semantics(
                                label:
                                    '$subtitle · ${isActive ? context.l10n.activePane : context.l10n.inactivePane}',
                                excludeSemantics: true,
                                child: Container(
                                  key: Key(
                                    'shell-pane-header-number-$sessionId',
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 20,
                                    minHeight: 20,
                                    maxHeight: 20,
                                  ),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.panelElevated,
                                    borderRadius: BorderRadius.circular(
                                      palette.radius.sm,
                                    ),
                                  ),
                                  child: Text(
                                    '$paneNumber',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: metadataColor,
                                      fontWeight: FontWeight.w600,
                                      height: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              title,
                              key: Key('shell-pane-header-title-$sessionId'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: foregroundColor,
                                fontWeight: FontWeight.w700,
                                height: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showIndicators && indicators.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: _TerminalPaneHeaderIndicatorStrip(
                        sessionId: sessionId,
                        indicators: indicators,
                        foregroundColor: foregroundColor,
                        borderColor: palette.border,
                        backgroundColor: palette.panel.withValues(alpha: 0.38),
                        onActivate: onActivate,
                      ),
                    ),
                  ],
                  if (actions.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    ...actions,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TerminalPaneHeaderIndicatorChip extends StatelessWidget {
  const _TerminalPaneHeaderIndicatorChip({
    super.key,
    required this.indicator,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.onActivate,
  });

  final _TerminalPaneHeaderIndicator indicator;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final chip = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 112, minHeight: isIos ? 44 : 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                indicator.icon,
                size: 12,
                color: foregroundColor.withValues(alpha: 0.82),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  indicator.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: foregroundColor,
                    fontSize: 10.5,
                    height: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Tooltip(
      message: indicator.tooltip,
      child: Semantics(
        label: indicator.tooltip,
        button: true,
        onTap: onActivate,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onActivate,
            child: chip,
          ),
        ),
      ),
    );
  }
}

class _TerminalPaneHeaderIndicatorStrip extends StatelessWidget {
  const _TerminalPaneHeaderIndicatorStrip({
    required this.sessionId,
    required this.indicators,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.onActivate,
  });

  final String sessionId;
  final List<_TerminalPaneHeaderIndicator> indicators;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: SingleChildScrollView(
        reverse: true,
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final indicator in indicators) ...[
              _TerminalPaneHeaderIndicatorChip(
                key: Key(
                  'shell-pane-header-indicator-${indicator.kind}-$sessionId',
                ),
                indicator: indicator,
                foregroundColor: foregroundColor,
                borderColor: borderColor,
                backgroundColor: backgroundColor,
                onActivate: onActivate,
              ),
              const SizedBox(width: 4),
            ],
          ],
        ),
      ),
    );
  }
}

// EditableText's default desktop outside action also unfocuses on secondary
// clicks. Preserve the current editor while inspecting another pane; a menu
// may still take focus explicitly and primary clicks retain platform behavior.
class _PaneComposerTapOutsideAction
    extends Action<EditableTextTapOutsideIntent> {
  @override
  Object? invoke(EditableTextTapOutsideIntent intent) {
    final desktop = switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.linux ||
      TargetPlatform.windows => true,
      _ => false,
    };
    if (desktop &&
        (intent.pointerDownEvent.buttons & kSecondaryMouseButton) != 0) {
      return null;
    }
    return callingAction?.invoke(intent);
  }
}

class _TerminalPaneHeaderAction extends StatelessWidget {
  const _TerminalPaneHeaderAction({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.palette,
    required this.onPressed,
    this.selected = false,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final AppThemeTokens palette;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final enabled = onPressed != null;
    final color = selected
        ? palette.focusRing
        : enabled
        ? palette.textMuted
        : palette.textSubtle.withValues(alpha: 0.54);
    return _buildCompactActionButton(
      key: buttonKey,
      tooltip: tooltip,
      icon: Icon(icon, color: color),
      onPressed: onPressed,
      splashRadius: isIos ? 22 : 14,
      iconSize: isIos ? 18 : 15,
      constraints: BoxConstraints.tightFor(
        width: isIos ? 44 : 26,
        height: isIos ? 44 : 24,
      ),
      padding: EdgeInsets.zero,
      isSelected: selected,
      selectedIcon: Icon(icon, color: color),
    );
  }
}
