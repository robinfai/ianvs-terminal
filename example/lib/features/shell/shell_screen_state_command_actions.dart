part of 'shell_screen.dart';

extension _ShellScreenStateCommandActions on _ShellScreenState {
  bool _useAnimations(bool enabled) =>
      enabled && !MediaQuery.disableAnimationsOf(context);

  Future<bool> _executeProductionActionIfBound({
    required ShellActionProductionRuntimeAdapter adapter,
    required TerminalActionId action,
  }) async {
    if (!adapter.isReady) {
      return false;
    }
    if (!adapter.executor.wiringState.bindings.contains(action)) {
      return false;
    }
    final result = await adapter.executor.execute(action);
    return result.completed;
  }

  bool _dispatchProductionShortcutIfBound({
    required ShellActionProductionRuntimeAdapter adapter,
    required TerminalActionId action,
  }) {
    if (!adapter.isReady) {
      return false;
    }
    if (!adapter.executor.wiringState.bindings.contains(action)) {
      return false;
    }
    unawaited(adapter.executor.execute(action));
    return true;
  }

  Future<void> _openCommandMenu(
    SessionController sessionController,
    SessionState sessionState,
  ) async {
    final l10n = context.l10n;
    final defaultProfile = _effectiveDefaultProfileFor(
      sessionState.profiles,
      sessionState.defaultProfileId,
    );
    final animationsEnabled = _useAnimations(
      ref.read(shellAnimationsEnabledProvider),
    );
    if (_isCommandMenuOpen) {
      return;
    }
    final focusBeforeMenu = FocusManager.instance.primaryFocus;

    _mutateState(() {
      _isCommandMenuOpen = true;
    });
    _publishAcceptanceSnapshot(sessionState);

    final activeSessionIdBeforeOpen = sessionState.activeSessionId;
    final hasActiveSession = activeSessionIdBeforeOpen != null;
    final isActiveSessionSsh =
        _sftpTargetFor(sessionState, activeSessionIdBeforeOpen) != null;
    final isActiveSessionReadOnly =
        activeSessionIdBeforeOpen != null &&
        _isSessionReadOnly(activeSessionIdBeforeOpen);
    final isActiveSessionRecording =
        activeSessionIdBeforeOpen != null &&
        sessionState.recordingSessionIds.contains(activeSessionIdBeforeOpen);
    final isActiveRecordingPendingSave =
        activeSessionIdBeforeOpen != null &&
        sessionState.recordingPendingSaveSessionIds.contains(
          activeSessionIdBeforeOpen,
        );
    final isActiveRecordingBusy =
        activeSessionIdBeforeOpen != null &&
        sessionState.recordingBusySessionIds.contains(
          activeSessionIdBeforeOpen,
        );
    Widget commandMenu() {
      return _ShellCommandMenu(
        launcherShortcutLabel: _launcherShortcutLabel(),
        newTabShortcutLabel: _newTabShortcutLabel(),
        searchShortcutLabel: _searchShortcutLabel(),
        clearBufferShortcutLabel: _clearBufferShortcutLabel(),
        hasDefaultProfile: _canOpenNewSessionLauncher(sessionState),
        hasActiveSession: hasActiveSession,
        isActiveSessionExited:
            activeSessionIdBeforeOpen != null &&
            _paneForSession(
                  sessionState,
                  activeSessionIdBeforeOpen,
                )?.isExited ==
                true,
        isActiveSessionSsh: isActiveSessionSsh,
        canReopenClosedTab: sessionController.canReopenClosedTab,
        isActiveSessionReadOnly: isActiveSessionReadOnly,
        isActiveSessionRecording: isActiveSessionRecording,
        isActiveRecordingPendingSave: isActiveRecordingPendingSave,
        isActiveRecordingBusy: isActiveRecordingBusy,
        modeSelection:
            context.usesTouchControlDensity && activeSessionIdBeforeOpen != null
            ? _MobileTerminalModes(
                sessionId: activeSessionIdBeforeOpen,
                hasUnifiedWorkspace: () =>
                    _mobileRequiresLlm &&
                    _openAiSessions.contains(activeSessionIdBeforeOpen),
              )
            : null,
      );
    }

    final commandMenuRoute = RawDialogRoute<Object>(
      barrierDismissible: true,
      barrierLabel: l10n.closeCommandPalette,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: animationsEnabled
          ? const Duration(milliseconds: 160)
          : Duration.zero,
      pageBuilder: (_, _, _) {
        return SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                MediaQuery.sizeOf(context).height * .14,
                14,
                10,
              ),
              child: commandMenu(),
            ),
          ),
        );
      },
      transitionBuilder: (dialogContext, animation, _, child) {
        if (!animationsEnabled) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
    final Object? selection;
    if (context.usesMobileNavigation) {
      FocusManager.instance.primaryFocus?.unfocus();
      selection = await showModalBottomSheet<Object>(
        context: context,
        sheetAnimationStyle: animationsEnabled
            ? null
            : AnimationStyle.noAnimation,
        useRootNavigator: true,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _MobileSessionMenu(
          sessionId: activeSessionIdBeforeOpen,
          hasUnifiedWorkspace: () =>
              _mobileRequiresLlm &&
              _openAiSessions.contains(activeSessionIdBeforeOpen),
          readOnly: isActiveSessionReadOnly,
          canReopen: sessionController.canReopenClosedTab,
        ),
      );
    } else {
      selection = await Navigator.of(
        context,
        rootNavigator: true,
      ).push<Object>(commandMenuRoute);
      await commandMenuRoute.completed;
    }

    if (!mounted) {
      return;
    }

    _mutateState(() {
      _isCommandMenuOpen = false;
    });
    _publishAcceptanceSnapshot();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      return;
    }

    if (selection is _MobileConnectionMenuAction) {
      if (activeSessionIdBeforeOpen != null) {
        switch (selection) {
          case _MobileConnectionMenuAction.reconnect:
            await _reconnectMobileSession(activeSessionIdBeforeOpen);
          case _MobileConnectionMenuAction.close:
            await _closeMobileSession(activeSessionIdBeforeOpen);
        }
      }
      return;
    }
    if (selection == _TerminalModeMenuAction.recheck) {
      if (activeSessionIdBeforeOpen != null) {
        _refreshTerminalSupport(
          activeSessionIdBeforeOpen,
          recheckSupport: true,
        );
      }
      return;
    }
    if (selection is TerminalViewMode) {
      if (activeSessionIdBeforeOpen != null) {
        _selectTerminalMode(
          sessionController,
          activeSessionIdBeforeOpen,
          selection,
        );
      }
      return;
    }
    final action = selection as TerminalActionId?;
    final currentState = ref.read(sessionControllerProvider);
    final currentSessionId = currentState.activeSessionId;
    final productionMenuAdapter = _buildScopedProductionActionAdapter(
      requiredActionNames: const {
        'newTab',
        'closeTab',
        'reopenClosedTab',
        'reopenClosedPane',
        'duplicateCurrentCwd',

        'splitRight',
        'splitDown',
        'closePane',
        'focusNextPane',
        'focusPreviousPane',
        'resizePane',
        'swapPane',
        'zoomPane',
        'copy',
        'copyCommandOutput',

        'paste',

        'instantReplay',
        'toggleReadOnly',
        'clearBuffer',

        'searchScrollback',
        'previousPrompt',
        'nextPrompt',

        'openDefaults',
        'defaults',
        'profiles',

        'exportScrollback',
        'exportDiagnostics',
      },
      callbacks: ShellActionProductionCallbacks(
        newTab: (_) {
          if (!_canOpenNewSessionLauncher(currentState)) {
            return ShellActionBindingResult.skipped(
              l10n.noTerminalSessionOptionAvailable,
            );
          }
          unawaited(_openNewTabAction(sessionController, currentState));
          return const ShellActionBindingResult.completed();
        },
        closeTab: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.closeTabRequiresActiveSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          if (currentTab == null) {
            return ShellActionBindingResult.skipped(
              l10n.closeTabRequiresActiveTab,
            );
          }
          _closeTab(sessionController, currentState, currentTab.sessionId);
          return const ShellActionBindingResult.completed();
        },
        duplicateCurrentCwd: (_) {
          if (defaultProfile == null || currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.duplicateCwdRequiresProfileSession,
            );
          }
          final currentPane = _paneForSession(currentState, currentSessionId);
          final currentDirectory =
              currentPane?.shellIntegration.currentDirectory;
          if (currentDirectory == null || currentDirectory.isEmpty) {
            return ShellActionBindingResult.skipped(
              l10n.noCurrentDirectoryAvailable,
            );
          }
          if (_profileForPane(currentPane!, currentState.profiles)?.isSsh ==
                  true ||
              _shellHostIsRemote(currentPane.shellIntegration.hostname)) {
            return ShellActionBindingResult.skipped(
              l10n.remoteDirectoryCannotDuplicate,
            );
          }
          _createSession(
            sessionController,
            (_profileForPane(currentPane, currentState.profiles) ??
                    defaultProfile)
                .copyWith(cwd: currentDirectory),
            returningToLayout: activeSessionIdBeforeOpen == null,
          );
          final duplicateSessionId = ref
              .read(sessionControllerProvider)
              .activeSessionId;
          if (duplicateSessionId == null ||
              duplicateSessionId == currentSessionId) {
            return ShellActionBindingResult.skipped(
              l10n.noDuplicatedSessionCreated,
            );
          }
          return const ShellActionBindingResult.completed();
        },
        reopenClosedTab: (_) {
          if (!sessionController.canReopenClosedTab) {
            return ShellActionBindingResult.skipped(
              l10n.noRecentlyClosedTabAvailable,
            );
          }
          sessionController.reopenClosedTab();
          _focusSession(ref.read(sessionControllerProvider).activeSessionId);
          return const ShellActionBindingResult.completed();
        },
        reopenClosedPane: (_) {
          if (!sessionController.canReopenClosedPane) {
            return ShellActionBindingResult.skipped(
              l10n.noRecentlyClosedPaneForTab,
            );
          }
          final reopenedSessionId = sessionController.reopenClosedPane(
            onPlacementFallback: () =>
                _showShellSnackBar(context.l10n.reopenedPanePlacementFallback),
          );
          if (reopenedSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.noRecentlyClosedPaneReopened,
            );
          }
          _syncZoomedPaneForActivation(
            _tabForSession(
              ref.read(sessionControllerProvider),
              reopenedSessionId,
            ),
            reopenedSessionId,
          );
          _focusSession(reopenedSessionId);
          return const ShellActionBindingResult.completed();
        },
        closePane: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.closePaneRequiresActiveSession,
            );
          }
          _closeSession(sessionController, currentState, currentSessionId);
          return const ShellActionBindingResult.completed();
        },

        splitRight: (_) {
          if (defaultProfile == null || currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.splitRightRequiresProfileSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          final paneManagementBlockedReason = currentTab == null
              ? null
              : _zoomedPaneManagementUnavailableReason(currentTab);
          if (paneManagementBlockedReason != null) {
            return ShellActionBindingResult.skipped(
              paneManagementBlockedReason,
            );
          }
          final conflictReason = _splitAxisConflictReason(
            currentState,
            currentSessionId,
            TerminalSplitAxis.horizontal,
          );
          if (conflictReason != null) {
            return ShellActionBindingResult.skipped(conflictReason);
          }
          if (!_splitActiveSession(
            sessionController,
            defaultProfile,
            TerminalSplitAxis.horizontal,
          )) {
            return ShellActionBindingResult.skipped(l10n.splitRightUnavailable);
          }
          return const ShellActionBindingResult.completed();
        },
        splitDown: (_) {
          if (defaultProfile == null || currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.splitDownRequiresProfileSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          final paneManagementBlockedReason = currentTab == null
              ? null
              : _zoomedPaneManagementUnavailableReason(currentTab);
          if (paneManagementBlockedReason != null) {
            return ShellActionBindingResult.skipped(
              paneManagementBlockedReason,
            );
          }
          final conflictReason = _splitAxisConflictReason(
            currentState,
            currentSessionId,
            TerminalSplitAxis.vertical,
          );
          if (conflictReason != null) {
            return ShellActionBindingResult.skipped(conflictReason);
          }
          if (!_splitActiveSession(
            sessionController,
            defaultProfile,
            TerminalSplitAxis.vertical,
          )) {
            return ShellActionBindingResult.skipped(l10n.splitDownUnavailable);
          }
          return const ShellActionBindingResult.completed();
        },
        focusNextPane: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.focusNextPaneRequiresSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          if (currentTab == null ||
              !_focusRelativePane(
                sessionController,
                currentTab,
                currentSessionId,
                delta: 1,
              )) {
            return ShellActionBindingResult.skipped(l10n.noNextPaneAvailable);
          }
          return const ShellActionBindingResult.completed();
        },
        focusPreviousPane: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.focusPreviousPaneRequiresSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          if (currentTab == null ||
              !_focusRelativePane(
                sessionController,
                currentTab,
                currentSessionId,
                delta: -1,
              )) {
            return ShellActionBindingResult.skipped(
              l10n.noPreviousPaneAvailable,
            );
          }
          return const ShellActionBindingResult.completed();
        },
        resizePaneRight: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.resizePaneRequiresSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          final blockedReason = currentTab == null
              ? null
              : _zoomedPaneManagementUnavailableReason(currentTab);
          if (blockedReason != null) {
            return ShellActionBindingResult.skipped(blockedReason);
          }
          if (currentTab == null) {
            return ShellActionBindingResult.skipped(
              l10n.resizePaneRequiresTwoPanes,
            );
          }
          final growthBlockedReason = _growActivePaneUnavailableReason(
            currentTab,
            currentSessionId,
          );
          if (growthBlockedReason != null ||
              !_growActivePane(currentTab, currentSessionId)) {
            return ShellActionBindingResult.skipped(
              growthBlockedReason ?? l10n.resizePaneRequiresTwoPanes,
            );
          }
          _focusSession(currentSessionId);
          return const ShellActionBindingResult.completed();
        },
        swapPane: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.swapPaneRequiresSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          final blockedReason = currentTab == null
              ? null
              : _zoomedPaneManagementUnavailableReason(currentTab);
          if (blockedReason != null) {
            return ShellActionBindingResult.skipped(blockedReason);
          }
          if ((currentTab?.effectivePanes.length ?? 0) < 2) {
            return ShellActionBindingResult.skipped(
              l10n.swapPaneRequiresTwoPanes,
            );
          }
          sessionController.swapActivePaneWithSibling();
          _focusSession(currentSessionId);
          return const ShellActionBindingResult.completed();
        },
        zoomPane: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.zoomPaneRequiresSession,
            );
          }
          final currentTab = _tabForSession(currentState, currentSessionId);
          if ((currentTab?.effectivePanes.length ?? 0) < 2) {
            return ShellActionBindingResult.skipped(
              l10n.zoomPaneRequiresTwoPanes,
            );
          }
          _mutateState(() {
            _zoomedPaneSessionId = _zoomedPaneSessionId == currentSessionId
                ? null
                : currentSessionId;
          });
          _focusSession(currentSessionId);
          return const ShellActionBindingResult.completed();
        },
        copy: (_) async {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(l10n.copyRequiresSession);
          }
          final selectionController = _selectionControllers[currentSessionId];
          if (selectionController == null) {
            return ShellActionBindingResult.skipped(
              l10n.copyRequiresSelectionController,
            );
          }
          await _copySelection(
            sessionController,
            currentSessionId,
            selectionController,
          );
          _restoreSessionFocus(
            activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
            activeSessionIdAfterClose: currentSessionId,
          );
          return const ShellActionBindingResult.completed();
        },
        copyCommandOutput: (_) async {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.copyCommandOutputRequiresSession,
            );
          }
          final selectionController = _selectionControllers.putIfAbsent(
            currentSessionId,
            SelectionController.new,
          );
          final selected = _selectLastCommandOutput(
            sessionController,
            currentSessionId,
            selectionController,
          );
          if (!selected) {
            _restoreSessionFocus(
              activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
              activeSessionIdAfterClose: currentSessionId,
            );
            return ShellActionBindingResult.skipped(
              l10n.noCommandOutputAvailable,
            );
          }
          await _copySelection(
            sessionController,
            currentSessionId,
            selectionController,
          );
          _restoreSessionFocus(
            activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
            activeSessionIdAfterClose: currentSessionId,
          );
          return const ShellActionBindingResult.completed();
        },

        paste: (_) async {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(l10n.pasteRequiresSession);
          }
          await _pasteToSession(currentSessionId);
          _restoreSessionFocus(
            activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
            activeSessionIdAfterClose: currentSessionId,
          );
          return const ShellActionBindingResult.completed();
        },

        instantReplay: (_) async {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(l10n.replayRequiresSession);
          }
          await _openInstantReplay(sessionState);
          return const ShellActionBindingResult.completed();
        },
        toggleReadOnly: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.readOnlyRequiresSession,
            );
          }
          final willEnableReadOnly = !_isSessionReadOnly(currentSessionId);
          _toggleReadOnlySession(currentSessionId);
          if (mounted) {
            AppNotifications.show(
              context,
              SnackBar(
                content: Text(
                  willEnableReadOnly
                      ? l10n.readOnlyEnabledNotice
                      : l10n.readOnlyDisabledNotice,
                ),
              ),
            );
          }
          return const ShellActionBindingResult.completed();
        },
        clearBuffer: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.clearBufferRequiresSession,
            );
          }
          final unavailable = _bufferClearUnavailableReason(currentSessionId);
          if (unavailable != null) {
            return ShellActionBindingResult.skipped(unavailable);
          }
          final cleared = ref
              .read(terminalRuntimeControllerProvider)
              .clearBuffer(currentSessionId);
          if (cleared) {
            ref
                .read(sessionControllerProvider.notifier)
                .clearPromptMarks(currentSessionId);
            _showShellSnackBar(
              l10n.bufferClearedCommandKept,
              kind: AppNoticeKind.success,
            );
          }
          if (!cleared && mounted) {
            AppNotifications.message(context, l10n.clearBufferRequiresNative);
          }
          return ShellActionBindingResult.completed(
            cleared ? l10n.bufferCleared : l10n.clearBufferUnsupported,
          );
        },

        searchScrollback: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(l10n.searchRequiresSession);
          }
          _openSearch();
          return const ShellActionBindingResult.completed();
        },
        previousPrompt: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.previousPromptRequiresSession,
            );
          }
          _navigateShellPrompt(currentSessionId, direction: -1);
          return const ShellActionBindingResult.completed();
        },
        nextPrompt: (_) {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.nextPromptRequiresSession,
            );
          }
          _navigateShellPrompt(currentSessionId, direction: 1);
          return const ShellActionBindingResult.completed();
        },

        openDefaults: (_) async {
          await _openDefaultsAndAppearance(sessionController, sessionState);
          return const ShellActionBindingResult.completed();
        },
        defaults: (_) async {
          await _openDefaultsAndAppearance(sessionController, sessionState);
          return const ShellActionBindingResult.completed();
        },
        profiles: (_) async {
          await _openProfilesSheet(sessionController, sessionState);
          return const ShellActionBindingResult.completed();
        },

        exportScrollback: (_) async {
          if (currentSessionId == null) {
            return ShellActionBindingResult.skipped(
              l10n.exportScrollbackRequiresSession,
            );
          }
          if (context.usesMobileNavigation) {
            final content = _scrollbackExportContent(currentSessionId);
            if (content.trim().isEmpty) {
              return ShellActionBindingResult.skipped(
                l10n.noVisibleContentToExport,
              );
            }
            await ClipboardBridge.copy(content);
            if (mounted) {
              _showShellSnackBar(
                l10n.mobileHistoryCopied,
                kind: AppNoticeKind.success,
              );
            }
            return ShellActionBindingResult.completed(l10n.mobileHistoryCopied);
          }
          final file = await _exportVisibleFrame(currentSessionId);
          if (file == null) {
            return ShellActionBindingResult.skipped(
              l10n.noVisibleContentToExport,
            );
          }
          if (mounted) {
            _showShellPathSnackBar(
              message: l10n.scrollbackExported,
              path: file.path,
            );
          }
          return ShellActionBindingResult.completed(
            l10n.exportedTerminalScrollback,
          );
        },
        exportDiagnostics: (_) async {
          if (currentSessionId == null) {
            if (mounted) {
              AppNotifications.message(
                context,
                l10n.exportDiagnosticsRequiresSession,
              );
            }
            return ShellActionBindingResult.skipped(
              l10n.exportDiagnosticsRequiresSession,
            );
          }
          final directory = await _exportDiagnosticsBundle(currentState);
          if (directory == null) {
            if (mounted) {
              AppNotifications.message(
                context,
                l10n.diagnosticsExportUnavailable,
              );
            }
            return ShellActionBindingResult.skipped(
              l10n.diagnosticsExportUnavailable,
            );
          }
          if (mounted) {
            _showShellPathSnackBar(
              message: l10n.diagnosticsExported,
              path: directory.path,
              kind: AppNoticeKind.success,
            );
          }
          return ShellActionBindingResult.completed(
            l10n.exportedTerminalDiagnostics,
          );
        },
      ),
    );
    if (action != null &&
        await _executeProductionActionIfBound(
          adapter: productionMenuAdapter,
          action: action,
        )) {
      return;
    }
    switch (action) {
      case TerminalActionId.showShellCapabilities:
        if (currentSessionId != null) {
          await _showShellCapabilities(currentSessionId);
        }
        return;
      case TerminalActionId.openRecording:
        await _openRecordingLibrary(returnFocus: focusBeforeMenu);
        return;
      case TerminalActionId.openTerminalAtFolder:
        await _openTerminalAtFolderFromPicker();
        return;
      case TerminalActionId.newTab:
        if (!_canOpenNewSessionLauncher(currentState)) {
          return;
        }
        await _openNewTabAction(sessionController, currentState);
        return;

      case TerminalActionId.openSftpPanel:
        _openSftpPanel(currentState, currentSessionId);
        return;
      case TerminalActionId.splitRight:
        if (defaultProfile == null || currentSessionId == null) {
          return;
        }
        _splitActiveSession(
          sessionController,
          defaultProfile,
          TerminalSplitAxis.horizontal,
        );
        return;
      case TerminalActionId.splitDown:
        if (defaultProfile == null || currentSessionId == null) {
          return;
        }
        _splitActiveSession(
          sessionController,
          defaultProfile,
          TerminalSplitAxis.vertical,
        );
        return;
      case TerminalActionId.copy:
        if (currentSessionId == null) {
          return;
        }
        final selectionController = _selectionControllers[currentSessionId];
        if (selectionController == null) {
          return;
        }
        await _copySelection(
          sessionController,
          currentSessionId,
          selectionController,
        );
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: currentSessionId,
        );
        return;

      case TerminalActionId.paste:
        if (currentSessionId == null) {
          return;
        }
        await _pasteToSession(currentSessionId);
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: currentSessionId,
        );
        return;

      case TerminalActionId.instantReplay:
        if (currentSessionId == null) {
          return;
        }
        await _openInstantReplay(sessionState);
        return;
      case TerminalActionId.toggleSessionRecording:
        await _toggleActiveSessionRecording(
          sessionController,
          currentSessionId,
        );
        return;
      case TerminalActionId.search:
        if (currentSessionId == null) {
          return;
        }
        _toggleSearch();
        return;

      case TerminalActionId.defaults:
        await _openDefaultsAndAppearance(sessionController, sessionState);
        return;
      case TerminalActionId.profiles:
        await _openProfilesSheet(sessionController, sessionState);
        return;

      case TerminalActionId.openDefaults:
        await _openDefaultsAndAppearance(sessionController, sessionState);
        return;
      case TerminalActionId.activateTab:
        return;
      case TerminalActionId.openLauncher:
      case TerminalActionId.openCommandMenu:
      case TerminalActionId.closeActiveTab:
        return;
      case null:
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: currentSessionId,
        );
        return;
      default:
        return;
    }
  }

  Future<void> _openTabContextMenu(
    SessionController sessionController,
    SessionState sessionState,
    TerminalTab tab,
    Offset position, {
    String? paneSessionId,
  }) async {
    final defaultProfile = _effectiveDefaultProfileFor(
      sessionState.profiles,
      sessionState.defaultProfileId,
    );
    final targetSessionId = paneSessionId ?? tab.activeSessionId;
    final originalPaneIds = {
      for (final pane in tab.effectivePanes) pane.sessionId,
    };
    final hasMultiplePanes = tab.effectivePanes.length > 1;
    final paneManagementBlockedReason = _zoomedPaneManagementUnavailableReason(
      tab,
    );
    final splitRightBlockedReason =
        paneManagementBlockedReason ??
        _splitAxisConflictReason(
          sessionState,
          targetSessionId,
          TerminalSplitAxis.horizontal,
        );
    final splitDownBlockedReason =
        paneManagementBlockedReason ??
        _splitAxisConflictReason(
          sessionState,
          targetSessionId,
          TerminalSplitAxis.vertical,
        );
    final targetPane = tab.paneFor(targetSessionId);
    final hasCurrentDirectory =
        (targetPane?.shellIntegration.currentDirectory ?? '').isNotEmpty;
    final duplicateCwdBlockedReason = defaultProfile == null
        ? context.l10n.noDefaultProfileAvailable
        : !hasCurrentDirectory
        ? context.l10n.noCurrentDirectoryAvailable
        : (_profileForPane(targetPane!, sessionState.profiles)?.isSsh == true ||
              _shellHostIsRemote(targetPane.shellIntegration.hostname))
        ? context.l10n.remoteDirectoryCannotDuplicate
        : null;
    final growPaneBlockedReason = targetPane == null
        ? context.l10n.addAnotherPaneForAction
        : paneManagementBlockedReason ??
              _growActivePaneUnavailableReason(tab, targetSessionId);
    final reopenClosedPaneBlockedReason = sessionController.canReopenClosedPane
        ? null
        : context.l10n.noRecentlyClosedPaneForTab;
    final overlay = Overlay.of(context).context.findRenderObject();
    final overlaySize = overlay is RenderBox
        ? overlay.size
        : MediaQuery.sizeOf(context);

    PopupMenuItem<TerminalActionId> item({
      required TerminalActionId action,
      required IconData icon,
      required String title,
      required bool enabled,
      String? disabledReason,
    }) {
      final reason = enabled ? null : disabledReason;
      return PopupMenuItem<TerminalActionId>(
        key: paneSessionId == null
            ? null
            : Key('shell-pane-menu-${action.name}-$targetSessionId'),
        height: Theme.of(context).platform == TargetPlatform.macOS ? 32 : 48,
        padding: EdgeInsets.symmetric(
          horizontal: context.appTheme.spacing.lg,
          vertical: context.appTheme.spacing.sm,
        ),
        value: action,
        enabled: enabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: reason != null && paneSessionId != null
                  ? context.l10n.unavailableReason(reason)
                  : '',
              child: Row(
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(title)),
                ],
              ),
            ),
            if (reason != null && paneSessionId == null) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 28),
                child: Text(
                  context.l10n.unavailableReason(reason),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (!context.usesMobileNavigation) {
      _refreshTerminalSupport(targetSessionId);
    }
    final action = await showMenu<Object>(
      context: context,
      popUpAnimationStyle: appDialogAnimation(context),
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 1, 1),
        Offset.zero & overlaySize,
      ),
      items: [
        if (!context.usesMobileNavigation) ...[
          for (final mode in TerminalViewMode.values)
            TerminalModeMenuEntry(
              sessionId: targetSessionId,
              value: mode,
              hasUnifiedWorkspace: () =>
                  _openAiSessions.contains(targetSessionId),
            ),
          TerminalModeMenuEntry(
            sessionId: targetSessionId,
            value: _TerminalModeMenuAction.recheck,
          ),
          const PopupMenuDivider(),
        ],
        item(
          action: TerminalActionId.duplicateCurrentCwd,
          icon: Icons.create_new_folder_rounded,
          title: context.l10n.duplicateCurrentDirectory,
          enabled: duplicateCwdBlockedReason == null,
          disabledReason: duplicateCwdBlockedReason,
        ),
        item(
          action: TerminalActionId.splitRight,
          icon: Icons.vertical_split_rounded,
          title: context.l10n.terminalActionName('split_right'),
          enabled: defaultProfile != null && splitRightBlockedReason == null,
          disabledReason: splitRightBlockedReason,
        ),
        item(
          action: TerminalActionId.splitDown,
          icon: Icons.horizontal_split_rounded,
          title: context.l10n.terminalActionName('split_down'),
          enabled: defaultProfile != null && splitDownBlockedReason == null,
          disabledReason: splitDownBlockedReason,
        ),
        item(
          action: TerminalActionId.reopenClosedPane,
          icon: Icons.restore_page_rounded,
          title: context.l10n.terminalActionName('reopen_closed_pane'),
          enabled: reopenClosedPaneBlockedReason == null,
          disabledReason: reopenClosedPaneBlockedReason,
        ),

        if (paneSessionId != null)
          item(
            action: TerminalActionId.zoomPane,
            icon: _zoomedPaneSessionId == targetSessionId
                ? Icons.close_fullscreen_rounded
                : Icons.open_in_full_rounded,
            title: _zoomedPaneSessionId == targetSessionId
                ? context.l10n.unzoomPane
                : context.l10n.zoomPane,
            enabled: hasMultiplePanes,
          ),

        const PopupMenuDivider(),
        item(
          action: TerminalActionId.resizePane,
          icon: Icons.open_with_rounded,
          title: context.l10n.growActivePane,
          enabled: hasMultiplePanes && growPaneBlockedReason == null,
          disabledReason: growPaneBlockedReason,
        ),
        item(
          action: TerminalActionId.swapPane,
          icon: Icons.swap_horiz_rounded,
          title: context.l10n.swapActivePane,
          enabled: hasMultiplePanes && paneManagementBlockedReason == null,
          disabledReason: hasMultiplePanes
              ? paneManagementBlockedReason
              : context.l10n.addAnotherPaneForAction,
        ),
        const PopupMenuDivider(),
        item(
          action: TerminalActionId.closePane,
          icon: Icons.close_fullscreen_rounded,
          title: context.l10n.closeActivePane,
          enabled: true,
        ),
        item(
          action: TerminalActionId.closeActiveTab,
          icon: Icons.close_rounded,
          title: context.l10n.terminalActionName('close_active_tab'),
          enabled: true,
        ),
      ],
    );

    if (!mounted || action == null) {
      return;
    }
    final currentState = ref.read(sessionControllerProvider);
    // Detaching the root pane reuses its ID for a new tab. If original members
    // now live elsewhere, this menu no longer describes the same tab. Natural
    // exits do not count as moves, so explicit close-tab remains available.
    if (currentState.tabs.any(
      (currentTab) =>
          currentTab.sessionId != tab.sessionId &&
          currentTab.effectivePanes.any(
            (pane) => originalPaneIds.contains(pane.sessionId),
          ),
    )) {
      return;
    }
    if (action == _TerminalModeMenuAction.recheck ||
        action is TerminalViewMode) {
      final currentTab = _tabForSession(currentState, targetSessionId);
      if (currentTab?.sessionId != tab.sessionId) return;
    }
    if (action == _TerminalModeMenuAction.recheck) {
      _refreshTerminalSupport(targetSessionId, recheckSupport: true);
      return;
    }
    if (action is TerminalViewMode) {
      _selectTerminalMode(sessionController, targetSessionId, action);
      return;
    }
    await _runTabContextAction(
      sessionController,
      action as TerminalActionId,
      targetTabSessionId: tab.sessionId,
      targetPaneSessionId: targetSessionId,
    );
  }

  void _selectTerminalMode(
    SessionController sessionController,
    String sessionId,
    TerminalViewMode mode,
  ) {
    final session = _composerSessions[sessionId];
    final pane = _paneForSession(
      ref.read(sessionControllerProvider),
      sessionId,
    );
    if (session == null || pane == null) return;
    session.updateEnvironment(pane, readOnly: _isSessionReadOnly(sessionId));
    if (!session.selectMode(mode)) return;
    _activateSession(sessionController, sessionId, requestFocus: false);
    if (mode == TerminalViewMode.blocks) {
      _openAi(sessionId);
      return;
    }
    // A manual terminal choice also leaves the AI workspace that covers it.
    // Keep its task/draft, revoke pending agent input, then focus the chosen view.
    _takeOverAiInput(sessionId);
  }

  void _refreshTerminalSupport(
    String sessionId, {
    bool recheckSupport = false,
  }) {
    final pane = _paneForSession(
      ref.read(sessionControllerProvider),
      sessionId,
    );
    if (pane == null) return;
    final wasInitialized = _composerSessions.containsKey(sessionId);
    final session = _composerFor(sessionId);
    final readOnly = _isSessionReadOnly(sessionId);
    session.updateEnvironment(pane, readOnly: readOnly);
    if (pane.isExited || readOnly) return;
    if (!wasInitialized) {
      // Restored/background tabs may never have mounted a ComposerPane.
      // Observe their handshake without activating the tab or granting input.
      // Keep polling so an open menu also sees a delayed shell becoming ready.
      session.setVisible(false);
    }
    session.refreshShellState(recheckSupport: recheckSupport);
  }

  Future<void> _runTabContextAction(
    SessionController sessionController,
    TerminalActionId action, {
    required String targetTabSessionId,
    required String targetPaneSessionId,
  }) async {
    final defaultProfile = _effectiveDefaultProfileFor(
      ref.read(sessionControllerProvider).profiles,
      ref.read(sessionControllerProvider).defaultProfileId,
    );
    final initialState = ref.read(sessionControllerProvider);
    TerminalTab? targetTab;
    for (final candidate in initialState.tabs) {
      if (candidate.sessionId == targetTabSessionId) {
        targetTab = candidate;
        break;
      }
    }
    if (targetTab == null) {
      return;
    }
    if (action == TerminalActionId.closeActiveTab) {
      _closeTab(sessionController, initialState, targetTab.sessionId);
      return;
    }

    final targetSessionId = targetPaneSessionId;
    if (!targetTab.containsSession(targetSessionId)) {
      return;
    }

    _activateSession(sessionController, targetSessionId);
    final currentState = ref.read(sessionControllerProvider);
    final currentSessionId = currentState.activeSessionId;
    if (currentSessionId == null) {
      return;
    }

    switch (action) {
      case TerminalActionId.duplicateCurrentCwd:
        if (defaultProfile == null) {
          return;
        }
        final currentPane = _paneForSession(currentState, currentSessionId);
        final currentDirectory = currentPane?.shellIntegration.currentDirectory;
        if (currentDirectory == null || currentDirectory.isEmpty) {
          return;
        }
        if (_profileForPane(currentPane!, currentState.profiles)?.isSsh ==
                true ||
            _shellHostIsRemote(currentPane.shellIntegration.hostname)) {
          _showShellSnackBar(context.l10n.remoteDirectoryCannotDuplicate);
          return;
        }
        _createSession(
          sessionController,
          (_profileForPane(currentPane, currentState.profiles) ??
                  defaultProfile)
              .copyWith(cwd: currentDirectory),
          returningToLayout: false,
        );
        return;
      case TerminalActionId.splitRight:
        if (defaultProfile == null) {
          return;
        }
        _splitActiveSession(
          sessionController,
          defaultProfile,
          TerminalSplitAxis.horizontal,
        );
        return;
      case TerminalActionId.splitDown:
        if (defaultProfile == null) {
          return;
        }
        _splitActiveSession(
          sessionController,
          defaultProfile,
          TerminalSplitAxis.vertical,
        );
        return;
      case TerminalActionId.reopenClosedPane:
        if (!sessionController.canReopenClosedPane) {
          return;
        }
        final reopenedSessionId = sessionController.reopenClosedPane(
          onPlacementFallback: () =>
              _showShellSnackBar(context.l10n.reopenedPanePlacementFallback),
        );
        if (reopenedSessionId != null) {
          _syncZoomedPaneForActivation(
            _tabForSession(
              ref.read(sessionControllerProvider),
              reopenedSessionId,
            ),
            reopenedSessionId,
          );
          _focusSession(reopenedSessionId);
        }
        return;

      case TerminalActionId.focusNextPane:
        final currentTab = _tabForSession(currentState, currentSessionId);
        if (currentTab != null) {
          _focusRelativePane(
            sessionController,
            currentTab,
            currentSessionId,
            delta: 1,
          );
        }
        return;
      case TerminalActionId.focusPreviousPane:
        final currentTab = _tabForSession(currentState, currentSessionId);
        if (currentTab != null) {
          _focusRelativePane(
            sessionController,
            currentTab,
            currentSessionId,
            delta: -1,
          );
        }
        return;
      case TerminalActionId.resizePane:
        final currentTab = _tabForSession(currentState, currentSessionId);
        if (currentTab == null) {
          return;
        }
        final blockedReason = _growActivePaneUnavailableReason(
          currentTab,
          currentSessionId,
        );
        if (_growActivePane(currentTab, currentSessionId)) {
          _focusSession(currentSessionId);
        } else if (blockedReason != null) {
          AppNotifications.message(context, blockedReason);
        }
        return;
      case TerminalActionId.swapPane:
        final currentTab = _tabForSession(currentState, currentSessionId);
        final blockedReason = currentTab == null
            ? null
            : _zoomedPaneManagementUnavailableReason(currentTab);
        if (blockedReason != null) {
          AppNotifications.message(context, blockedReason);
          return;
        }
        if ((currentTab?.effectivePanes.length ?? 0) < 2) {
          return;
        }
        sessionController.swapActivePaneWithSibling();
        _focusSession(currentSessionId);
        return;
      case TerminalActionId.zoomPane:
        final currentTab = _tabForSession(currentState, currentSessionId);
        if ((currentTab?.effectivePanes.length ?? 0) < 2) {
          return;
        }
        _mutateState(() {
          _zoomedPaneSessionId = _zoomedPaneSessionId == currentSessionId
              ? null
              : currentSessionId;
        });
        _focusSession(currentSessionId);
        return;
      case TerminalActionId.closePane:
        _closeSession(sessionController, currentState, currentSessionId);
        return;
      default:
        return;
    }
  }
}
