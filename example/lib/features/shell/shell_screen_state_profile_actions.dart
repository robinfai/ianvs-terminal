part of 'shell_screen.dart';

enum _ApiSyncConfigurationApplyResult { restartRequired, applied, unavailable }

extension _ShellScreenStateProfileActions on _ShellScreenState {
  bool get _localSessionsEnabled =>
      ref.read(terminalSessionLaunchPolicyProvider).localSessionsEnabled;
  bool get _customSshProfilesEnabled =>
      ref.read(customSshProfileConfigurationEnabledProvider);

  bool _canOpenNewSessionLauncher(SessionState sessionState) =>
      !_localSessionsEnabled || sessionState.profiles.isNotEmpty;

  Future<_ApiSyncConfigurationApplyResult>
  _applySavedApiSyncConfiguration() async {
    final apply = ref.read(applyApiSyncConfigurationProvider);
    if (apply == null) {
      return _ApiSyncConfigurationApplyResult.restartRequired;
    }
    await ref.read(localFirstSyncProvider)?.pause();
    try {
      await apply();
      return _ApiSyncConfigurationApplyResult.applied;
    } on Object {
      // Production marks the coordinator unavailable. The configuration is
      // already durable and local repositories remain authoritative.
      return _ApiSyncConfigurationApplyResult.unavailable;
    }
  }

  Future<void> _loadRemoteFallbackSnapshot() async {
    if (_remoteFallbackSnapshotLoadStarted) {
      return;
    }
    _remoteFallbackSnapshotLoadStarted = true;
    final controller = ref.read(dataApiRemoteFallbackControllerProvider);
    if (controller == null) {
      return;
    }
    try {
      final snapshot = await controller.loadSnapshot();
      if (!mounted) {
        return;
      }
      _mutateState(() => _remoteFallbackSnapshot = snapshot);
    } on Object {
      // A missing or damaged checkpoint must never turn an unrelated startup
      // failure into an automatic local-data switch.
    }
  }

  String _remoteFallbackCapturedAt(DataApiRemoteFallbackSnapshot snapshot) {
    final value = snapshot.capturedAt.toLocal();
    final material = MaterialLocalizations.of(context);
    return '${material.formatFullDate(value)} '
        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
  }

  Future<void> _confirmRemoteFallbackToLocal() async {
    final snapshot = _remoteFallbackSnapshot;
    final controller = ref.read(dataApiRemoteFallbackControllerProvider);
    if (snapshot == null || controller == null || _remoteFallbackSwitching) {
      return;
    }
    final capturedAt = _remoteFallbackCapturedAt(snapshot);
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: appDialogAnimation(context),
      builder: (dialogContext) => AlertDialog(
        key: const Key('remote-fallback-confirmation'),
        title: Text(dialogContext.l10n.remoteFallbackTitle),
        content: Text(
          dialogContext.l10n.remoteFallbackDescription(
            capturedAt,
            snapshot.summary.resourceCount,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.l10n.cancel),
          ),
          AppActionButton(
            buttonKey: const Key('remote-fallback-confirm'),
            icon: Icons.cloud_off_rounded,
            label: dialogContext.l10n.switchToLocalApi,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    _mutateState(() => _remoteFallbackSwitching = true);
    try {
      final result = await controller.fallbackToLocal();
      if (!mounted) {
        return;
      }
      _mutateState(() {
        _remoteFallbackSwitching = false;
        _remoteFallbackSnapshot = null;
      });
      await showDialog<void>(
        context: context,
        animationStyle: appDialogAnimation(context),
        builder: (dialogContext) => AlertDialog(
          key: const Key('remote-fallback-complete'),
          title: Text(dialogContext.l10n.remoteFallbackCompleteTitle),
          content: Text(
            dialogContext.l10n.remoteFallbackCompleteDescription(
              _remoteFallbackCapturedAt(result.snapshot),
            ),
          ),
          actions: [
            AppActionButton(
              buttonKey: const Key('remote-fallback-complete-ok'),
              label: dialogContext.l10n.ok,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      _mutateState(() => _remoteFallbackSwitching = false);
      _showShellSnackBar(context.l10n.remoteFallbackFailed(error.toString()));
    }
  }

  Future<void> _openNewTabAction(
    SessionController sessionController,
    SessionState sessionState,
  ) async {
    if (_isProfilesOpen) {
      return;
    }
    final defaultProfile = _effectiveDefaultProfileFor(
      sessionState.profiles,
      sessionState.defaultProfileId,
    );
    if (defaultProfile != null) {
      _createSession(
        sessionController,
        defaultProfile,
        returningToLayout: sessionState.activeSessionId == null,
      );
      return;
    }
    await _openNewSessionLauncher(sessionController, sessionState);
  }

  Future<void> _openNewSessionLauncher(
    SessionController sessionController,
    SessionState sessionState, {
    terminal.TerminalConnectionType initialConnectionType =
        terminal.TerminalConnectionType.local,
  }) async {
    if (_isProfilesOpen) {
      return;
    }
    _mutateState(() => _isProfilesOpen = true);
    await releaseTerminalInputForModal();
    if (!mounted) return;
    final activeSessionIdBeforeOpen = sessionState.activeSessionId;
    final animationsEnabled = _useAnimations(
      ref.read(shellAnimationsEnabledProvider),
    );
    Widget launcher(BuildContext context) => NewSessionLauncher(
      desktopDialog: !context.usesMobileNavigation,
      profiles: ref.read(sessionControllerProvider).profiles,
      localSessionsEnabled: _localSessionsEnabled,
      customSshProfilesEnabled: _customSshProfilesEnabled,
      initialConnectionType: initialConnectionType,
      importOpenSshProfiles: () =>
          ref.read(sshProfileImportServiceProvider).load(),
    );
    final result = context.usesMobileNavigation
        ? await showModalBottomSheet<NewSessionSelection>(
            context: context,
            backgroundColor: Colors.transparent,
            isScrollControlled: true,
            sheetAnimationStyle: animationsEnabled
                ? null
                : AnimationStyle.noAnimation,
            builder: launcher,
          )
        : await showDialog<NewSessionSelection>(
            context: context,
            animationStyle: animationsEnabled
                ? null
                : AnimationStyle.noAnimation,
            builder: (context) => Dialog(
              constraints: const BoxConstraints(maxWidth: 560),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: launcher(context),
            ),
          );
    if (!mounted) {
      return;
    }
    _mutateState(() => _isProfilesOpen = false);
    if (result == null) {
      _restoreSessionFocus(
        activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
        activeSessionIdAfterClose: ref
            .read(sessionControllerProvider)
            .activeSessionId,
      );
      return;
    }
    await _completeNewSessionSelection(
      sessionController,
      result,
      activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
    );
  }

  Future<void> _openSshProfileCreator(
    SessionController sessionController,
    SessionState sessionState,
  ) async {
    if (_isProfilesOpen) {
      return;
    }
    _mutateState(() => _isProfilesOpen = true);
    await releaseTerminalInputForModal();
    if (!mounted) return;
    final activeSessionIdBeforeOpen = sessionState.activeSessionId;
    final result = await showCreateSshProfileDialog(
      context,
      saveProfileAvailable: _customSshProfilesEnabled,
    );
    if (!mounted) {
      return;
    }
    _mutateState(() => _isProfilesOpen = false);
    if (result == null) {
      _restoreSessionFocus(
        activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
        activeSessionIdAfterClose: ref
            .read(sessionControllerProvider)
            .activeSessionId,
      );
      return;
    }
    await _completeNewSessionSelection(
      sessionController,
      NewSessionSelection(
        profile: result.profile,
        saveProfile: result.saveProfile,
      ),
      activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
    );
  }

  Future<void> _completeNewSessionSelection(
    SessionController sessionController,
    NewSessionSelection result, {
    required String? activeSessionIdBeforeOpen,
  }) async {
    final l10n = context.l10n;
    final mobileNavigation = context.usesMobileNavigation;
    if (result.saveProfile) {
      try {
        if (!_customSshProfilesEnabled) {
          throw const CustomSshProfileConfigurationUnavailableException();
        }
        await sessionController.saveProfile(result.profile);
        _showShellSnackBar(
          mobileNavigation && result.openSession
              ? l10n.mobileSavedConnection(result.profile.name)
              : l10n.sshProfileStored(
                  result.openSession ? 'saved' : 'imported',
                  result.profile.name,
                  _activeProfilePersistenceLabel(),
                ),
          kind: AppNoticeKind.success,
        );
      } on Object catch (error) {
        final connectOnce = await _showProfileSaveFailure(
          profileName: result.profile.name,
          error: error,
          allowConnectOnce: result.openSession,
        );
        if (!mounted || !connectOnce) {
          _restoreSessionFocus(
            activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
            activeSessionIdAfterClose: ref
                .read(sessionControllerProvider)
                .activeSessionId,
          );
          return;
        }
      }
    }
    if (!result.openSession) {
      _restoreSessionFocus(
        activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
        activeSessionIdAfterClose: ref
            .read(sessionControllerProvider)
            .activeSessionId,
      );
      return;
    }
    _createSession(
      sessionController,
      result.profile,
      returningToLayout: activeSessionIdBeforeOpen == null,
    );
  }

  Future<void> _handleNativeAppMenuAction(NativeAppMenuAction action) {
    switch (action) {
      case NativeAppMenuAction.newTab:
        final sessionState = ref.read(sessionControllerProvider);
        if (_canOpenNewSessionLauncher(sessionState)) {
          unawaited(
            _openNewTabAction(
              ref.read(sessionControllerProvider.notifier),
              sessionState,
            ),
          );
        }
      case NativeAppMenuAction.closeTab:
        if (_shellModalInputBlocked) return Future<void>.value();
        final state = ref.read(sessionControllerProvider);
        final tab = _tabForSession(state, state.activeSessionId);
        if (tab != null) {
          _closeTab(
            ref.read(sessionControllerProvider.notifier),
            state,
            tab.sessionId,
          );
        }
      case NativeAppMenuAction.newSshSession:
        final sessionState = ref.read(sessionControllerProvider);
        if (_canOpenNewSessionLauncher(sessionState)) {
          unawaited(
            _openNewSessionLauncher(
              ref.read(sessionControllerProvider.notifier),
              sessionState,
              initialConnectionType: terminal.TerminalConnectionType.ssh,
            ),
          );
        }
      case NativeAppMenuAction.settings:
        unawaited(
          _openDefaultsAndAppearance(
            ref.read(sessionControllerProvider.notifier),
            ref.read(sessionControllerProvider),
          ),
        );
    }
    return Future<void>.value();
  }

  Future<void> _confirmRepairTerminalConfig(
    SessionController sessionController,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: appDialogAnimation(context),
      builder: (dialogContext) => AlertDialog(
        key: const Key('terminal-config-repair-dialog'),
        title: Text(l10n.repairTerminalSettingsTitle),
        content: Text(l10n.repairTerminalSettingsDescription),
        actions: [
          TextButton(
            key: const Key('terminal-config-repair-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('terminal-config-repair-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.repairAndRetry),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await sessionController.repairTerminalConfigAndRetry();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      AppNotifications.message(
        context,
        l10n.terminalSettingsRepairFailed('$error'),
      );
    }
  }

  Future<void> _openDefaultsAndAppearance(
    SessionController sessionController,
    SessionState sessionState, {
    bool openDataServiceInitially = false,
  }) async {
    final l10n = context.l10n;
    if (_isDefaultsOpen) {
      return;
    }

    _mutateState(() {
      _isDefaultsOpen = true;
    });
    _publishAcceptanceSnapshot(sessionState);

    final dataApiConfigurationRepository = ref.read(
      dataApiConfigurationRepositoryProvider,
    );
    var dataApiConfiguration = const DataApiConfiguration.disabled();
    if (dataApiConfigurationRepository != null) {
      try {
        dataApiConfiguration = switch (dataApiConfigurationRepository) {
          final DataApiConfigurationRecoveryLoader recoveryLoader =>
            await recoveryLoader.loadForRecovery(),
          _ => await dataApiConfigurationRepository.load(),
        };
      } on Object catch (error) {
        if (mounted) {
          AppNotifications.show(
            context,
            SnackBar(
              content: Text(
                'Unable to read the data service configuration: $error',
              ),
            ),
          );
        }
      }
    }
    final dataApiConfigurationRecoveryRequired =
        ref.read(dataApiConfigurationRecoveryRequiredProvider) ||
        switch (dataApiConfigurationRepository) {
          final DataApiConfigurationRecoveryStatus status =>
            status.recoveryRequired,
          _ => false,
        };

    if (!mounted) {
      return;
    }

    final activeSessionIdBeforeOpen = sessionState.activeSessionId;
    Widget buildDefaults(BuildContext dialogContext) {
      return DefaultsAndAppearanceDialog(
        fullPage: Theme.of(context).platform != TargetPlatform.macOS,
        aiSettings: ref.read(aiSettingsProvider),
        accountManager: dataApiConfigurationRepository is DataApiAccountManager
            ? dataApiConfigurationRepository
            : null,
        onAccountChanged: () async {
          if (dataApiConfigurationRepository != null) {
            dataApiConfiguration = await dataApiConfigurationRepository.load();
          }
          await _applySavedApiSyncConfiguration();
        },
        profiles: sessionState.profiles,
        configuredDefaultProfileId: sessionState.configuredDefaultProfileId,
        effectiveDefaultProfileId: sessionState.defaultProfileId,
        themeMode: sessionState.themeMode,
        preferredTerminalMode: ref
            .read(sessionControllerProvider.notifier)
            .preferredTerminalModeOverride,
        languageMode: sessionState.languageMode,
        terminalViewportPadding: sessionState.terminalViewportPadding,
        restoreLayout: _notificationLocalConfig.layout.restoreLayout,
        sshWrapper: ref
            .read(sessionControllerProvider.notifier)
            .sshIntegrationDefaults
            .sshWrapper,
        sshAutoInject: ref
            .read(sessionControllerProvider.notifier)
            .sshIntegrationDefaults
            .sshAutoInject,
        osc52Policy: _clipboardConfig.osc52,
        openUrlPolicy: _hostActionsConfig.osc1337OpenUrl,
        requestAttentionPolicy: _hostActionsConfig.osc1337RequestAttention,
        reportVariableDecisions: _hostActionsConfig.osc1337ReportVariables,
        keybindings: _keybindingsConfig,
        dataApiConfiguration: dataApiConfiguration,
        activeDataApiDeployment:
            ref.read(applyApiSyncConfigurationProvider) != null
            ? dataApiConfiguration.deployment
            : widget.activeDataApiDeployment ??
                  ref.read(dataApiRuntimeProvider)?.deployment ??
                  dataApiConfiguration.deployment,
        dataApiConfigurationRecoveryRequired:
            dataApiConfigurationRecoveryRequired,
        localDataApiAvailable: defaultTargetPlatform == TargetPlatform.macOS,
        localSessionsEnabled: _localSessionsEnabled,
        masterKeyRepository: ref.read(portableMasterKeyRepositoryProvider),
        openDataServiceInitially: openDataServiceInitially,
      );
    }

    Widget buildPage(BuildContext context) => Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: context.appTheme.panel,
      body: buildDefaults(context),
    );
    final TransitionRoute<DefaultsAndAppearanceSelection> defaultsRoute =
        Theme.of(context).platform == TargetPlatform.macOS
        ? DialogRoute<DefaultsAndAppearanceSelection>(
            context: context,
            builder: buildDefaults,
            animationStyle: appDialogAnimation(context),
          )
        : MediaQuery.disableAnimationsOf(context)
        ? PageRouteBuilder<DefaultsAndAppearanceSelection>(
            pageBuilder: (context, animation, secondaryAnimation) =>
                buildPage(context),
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
          )
        : MaterialPageRoute<DefaultsAndAppearanceSelection>(builder: buildPage);
    final selection = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<DefaultsAndAppearanceSelection>(defaultsRoute);
    await defaultsRoute.completed;

    if (!mounted) {
      return;
    }

    _mutateState(() {
      _isDefaultsOpen = false;
    });
    _publishAcceptanceSnapshot();

    if (selection != null) {
      if (selection.openProfiles) {
        await _openProfilesSheet(
          sessionController,
          ref.read(sessionControllerProvider),
        );
        return;
      }
      final stateBeforeSave = ref.read(sessionControllerProvider);
      if (selection.configuredDefaultProfileId !=
          stateBeforeSave.configuredDefaultProfileId) {
        if (selection.configuredDefaultProfileId == null) {
          await sessionController.resetDefaultProfile();
        } else {
          await sessionController.setDefaultProfile(
            selection.configuredDefaultProfileId!,
          );
        }
      }
      if (selection.preferredTerminalMode !=
          sessionController.preferredTerminalModeOverride) {
        await sessionController.setPreferredTerminalMode(
          selection.preferredTerminalMode,
        );
      }
      if (selection.themeMode != stateBeforeSave.themeMode) {
        await sessionController.setThemeMode(selection.themeMode);
      }
      if (selection.languageMode != stateBeforeSave.languageMode) {
        await sessionController.setLanguageMode(selection.languageMode);
      }
      if (selection.terminalViewportPadding !=
          stateBeforeSave.terminalViewportPadding) {
        await sessionController.setTerminalViewportPadding(
          selection.terminalViewportPadding,
        );
      }
      await sessionController.setSshIntegrationDefaults(
        wrapper: selection.sshWrapper,
        autoInject: selection.sshAutoInject,
      );
      if (selection.restoreLayout !=
          _notificationLocalConfig.layout.restoreLayout) {
        await sessionController.setRestoreLayout(selection.restoreLayout);
        if (!mounted) {
          return;
        }
        _mutateState(() {
          _notificationLocalConfig = _notificationLocalConfig.copyWith(
            layout: LocalTerminalLayoutConfig(
              restoreLayout: selection.restoreLayout,
            ),
          );
        });
      }
      if (selection.osc52Policy != _clipboardConfig.osc52) {
        await sessionController.setOsc52Policy(selection.osc52Policy);
        if (!mounted) {
          return;
        }
        _mutateState(() {
          _clipboardConfig = _clipboardConfig.copyWith(
            osc52: selection.osc52Policy,
          );
        });
      }
      if (selection.openUrlPolicy != _hostActionsConfig.osc1337OpenUrl) {
        await sessionController.setOsc1337OpenUrlPolicy(
          selection.openUrlPolicy,
        );
        if (!mounted) {
          return;
        }
        _mutateState(() {
          _hostActionsConfig = _hostActionsConfig.copyWith(
            osc1337OpenUrl: selection.openUrlPolicy,
          );
        });
      }
      if (selection.requestAttentionPolicy !=
          _hostActionsConfig.osc1337RequestAttention) {
        await sessionController.setOsc1337RequestAttentionPolicy(
          selection.requestAttentionPolicy,
        );
        if (!mounted) {
          return;
        }
        _mutateState(() {
          _hostActionsConfig = _hostActionsConfig.copyWith(
            osc1337RequestAttention: selection.requestAttentionPolicy,
          );
        });
        if (selection.requestAttentionPolicy ==
            LocalTerminalRequestAttentionPolicy.disabled) {
          unawaited(_cancelAllOsc1337AttentionRequests());
        }
      }
      if (!mapEquals(
        selection.reportVariableDecisions,
        _hostActionsConfig.osc1337ReportVariables,
      )) {
        await sessionController.replaceOsc1337ReportVariableDecisions(
          selection.reportVariableDecisions,
        );
        if (!mounted) {
          return;
        }
        _mutateState(() {
          _hostActionsConfig = _hostActionsConfig.copyWith(
            osc1337ReportVariables: Map.unmodifiable(
              selection.reportVariableDecisions,
            ),
          );
        });
      }
      if (selection.keybindings != _keybindingsConfig) {
        await sessionController.setKeybindings(selection.keybindings);
        if (!mounted) {
          return;
        }
        _mutateState(() {
          _keybindingsConfig = selection.keybindings;
          _notificationLocalConfig = _notificationLocalConfig.copyWith(
            keybindings: selection.keybindings,
          );
        });
      }
      if (selection.dataApiConfiguration != dataApiConfiguration ||
          selection.dataApiRemoteLogin != null ||
          dataApiConfigurationRecoveryRequired) {
        if (dataApiConfigurationRepository == null) {
          if (mounted) {
            AppNotifications.message(
              context,
              l10n.dataServiceConfigurationUnavailable,
            );
          }
        } else {
          try {
            final remoteLogin = selection.dataApiRemoteLogin;
            if (selection.dataApiConfiguration.deployment ==
                DataApiDeployment.remote) {
              final DataApiRemoteConfigurationConnector? connector =
                  switch (dataApiConfigurationRepository) {
                    final DataApiRemoteConfigurationConnector value => value,
                    _ => null,
                  };
              if (remoteLogin == null || connector == null) {
                throw StateError(l10n.remoteAuthenticationUnavailable);
              }
              await connector.connectAndSaveRemote(remoteLogin);
            } else {
              await dataApiConfigurationRepository.save(
                selection.dataApiConfiguration,
              );
            }
            final applyResult = await _applySavedApiSyncConfiguration();
            if (mounted) {
              AppNotifications.message(
                context,
                switch (applyResult) {
                  _ApiSyncConfigurationApplyResult.restartRequired =>
                    l10n.dataServiceConfigurationSaved,
                  _ApiSyncConfigurationApplyResult.applied =>
                    l10n.dataServiceConfigurationApplied,
                  _ApiSyncConfigurationApplyResult.unavailable =>
                    l10n.dataServiceConfigurationSavedSyncUnavailable,
                },
                kind:
                    applyResult == _ApiSyncConfigurationApplyResult.unavailable
                    ? AppNoticeKind.failure
                    : AppNoticeKind.success,
              );
            }
          } on DataApiAppleLoginCanceled {
            // The configuration saga has rolled back; cancellation is not an error.
          } on DataApiRemoteRevocationPendingWarning {
            await _applySavedApiSyncConfiguration();
            if (mounted) {
              AppNotifications.show(
                context,
                SnackBar(
                  key: const Key('data-api-revocation-pending-warning'),
                  content: Text(
                    selection.dataApiConfiguration.deployment ==
                            DataApiDeployment.remote
                        ? l10n.dataServiceConfigurationSavedCleanupPending
                        : l10n.dataServiceSyncDisabledCleanupPending,
                  ),
                ),
              );
            }
          } on DataApiSecureSessionMutationException catch (warning) {
            if (warning.configurationSaved) {
              await _applySavedApiSyncConfiguration();
            }
            if (mounted) {
              AppNotifications.show(
                context,
                SnackBar(
                  key: const Key('data-api-secure-session-warning'),
                  content: Text(warning.toString()),
                ),
              );
            }
          } on Object catch (error) {
            if (mounted) {
              AppNotifications.show(
                context,
                SnackBar(
                  content: Text(
                    l10n.unableToSaveDataServiceConfiguration(error.toString()),
                  ),
                ),
              );
            }
          }
        }
      }
      final updatedProfile = selection.updatedProfile;
      if (updatedProfile != null) {
        await _saveProfileWithFeedback(sessionController, updatedProfile);
      }
    }

    _restoreSessionFocus(
      activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
      activeSessionIdAfterClose: ref
          .read(sessionControllerProvider)
          .activeSessionId,
    );
  }

  Future<void> _openProfilesSheet(
    SessionController sessionController,
    SessionState sessionState,
  ) async {
    final l10n = context.l10n;
    if (_isProfilesOpen) {
      return;
    }

    _mutateState(() {
      _isProfilesOpen = true;
    });
    _publishAcceptanceSnapshot(sessionState);

    final activeSessionIdBeforeOpen = sessionState.activeSessionId;
    final animationsEnabled = _useAnimations(
      ref.read(shellAnimationsEnabledProvider),
    );
    Widget profilesContent(BuildContext sheetContext) => ProfilesSheet(
      profiles: sessionState.profiles,
      effectiveDefaultProfileId: sessionState.defaultProfileId,
      localShellProfilesEnabled: _localSessionsEnabled,
      customSshProfilesEnabled: _customSshProfilesEnabled,
    );
    final result = Theme.of(context).platform == TargetPlatform.macOS
        ? await showDialog<ProfilesSheetResult>(
            context: context,
            builder: (context) => Dialog(
              backgroundColor: Theme.of(context).colorScheme.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: context.appTheme.border,
                  width: 1 / MediaQuery.devicePixelRatioOf(context),
                ),
              ),
              child: SizedBox(width: 960, child: profilesContent(context)),
            ),
          )
        : await showModalBottomSheet<ProfilesSheetResult>(
            context: context,
            showDragHandle: false,
            backgroundColor: Colors.transparent,
            isScrollControlled: true,
            sheetAnimationStyle: animationsEnabled
                ? null
                : AnimationStyle.noAnimation,
            builder: profilesContent,
          );

    if (!mounted) {
      return;
    }

    _mutateState(() {
      _isProfilesOpen = false;
    });
    _publishAcceptanceSnapshot();

    switch (result) {
      case OpenProfileResult(:final profile):
        _createSession(
          sessionController,
          profile,
          returningToLayout: activeSessionIdBeforeOpen == null,
        );
        return;
      case EditProfileResult(:final profile):
        final TerminalProfile? edited;
        var clearSecrets = const <ProfileSecretField>{};
        if (profile.isSsh) {
          final editResult = await showDialog<SshProfileEditorResult>(
            context: context,
            animationStyle: appDialogAnimation(context),
            useSafeArea: !context.usesMobileNavigation,
            builder: (dialogContext) => SshProfileEditorDialog(
              initialValue: profile,
              saveWhenPristine: false,
            ),
          );
          edited = editResult?.profile;
          clearSecrets = editResult?.clearSecrets ?? const {};
        } else {
          edited = await showDialog<TerminalProfile>(
            context: context,
            animationStyle: appDialogAnimation(context),
            builder: (dialogContext) => ProfileEditorDialog(
              initialValue: profile,
              saveWhenPristine: false,
            ),
          );
        }
        if (edited != null) {
          await _saveProfileWithFeedback(
            sessionController,
            edited,
            clearSecrets: clearSecrets,
          );
        }
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: ref
              .read(sessionControllerProvider)
              .activeSessionId,
        );
        return;
      case DeleteProfileResult(:final profile):
        final confirmed = await showDialog<bool>(
          context: context,
          animationStyle: appDialogAnimation(context),
          builder: (dialogContext) => AlertDialog(
            title: Text(dialogContext.l10n.deleteProfileQuestion),
            content: Text(
              dialogContext.l10n.deleteProfileWarning(profile.name),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(dialogContext.l10n.cancel),
              ),
              AppActionButton(
                buttonKey: const Key('confirm-delete-profile'),
                tone: AppActionTone.danger,
                label: dialogContext.l10n.delete,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          try {
            await sessionController.deleteProfile(profile.id);
            if (mounted) {
              AppNotifications.message(
                context,
                l10n.deletedProfile(profile.name),
                kind: AppNoticeKind.success,
              );
            }
          } on Object catch (error) {
            await _showProfileSaveFailure(
              profileName: profile.name,
              error: error,
              allowConnectOnce: false,
              title: l10n.profileWasNotDeleted,
              summary: l10n.profileStillStored(
                profile.name,
                _activeProfilePersistenceLabel(),
              ),
            );
          }
        }
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: ref
              .read(sessionControllerProvider)
              .activeSessionId,
        );
        return;
      case CreateProfileResult(:final connectionType):
        final template = _newProfileTemplate(
          sessionState.profiles,
          connectionType: connectionType,
        );
        final edited = connectionType == NewProfileConnectionType.sshSession
            ? (await showDialog<SshProfileEditorResult>(
                context: context,
                animationStyle: appDialogAnimation(context),
                useSafeArea: !context.usesMobileNavigation,
                builder: (dialogContext) => SshProfileEditorDialog(
                  initialValue: template,
                  saveWhenPristine: true,
                ),
              ))?.profile
            : await showDialog<TerminalProfile>(
                context: context,
                animationStyle: appDialogAnimation(context),
                builder: (dialogContext) => ProfileEditorDialog(
                  title: dialogContext.l10n.newProfile,
                  initialValue: template,
                  saveWhenPristine: true,
                ),
              );
        if (edited != null) {
          await _saveProfileWithFeedback(sessionController, edited);
        }
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: ref
              .read(sessionControllerProvider)
              .activeSessionId,
        );
        return;
      case null:
        _restoreSessionFocus(
          activeSessionIdBeforeOpen: activeSessionIdBeforeOpen,
          activeSessionIdAfterClose: ref
              .read(sessionControllerProvider)
              .activeSessionId,
        );
        return;
    }
  }

  TerminalProfile _newProfileTemplate(
    List<TerminalProfile> existingProfiles, {
    NewProfileConnectionType connectionType =
        NewProfileConnectionType.localShell,
  }) {
    final existingIds = {for (final profile in existingProfiles) profile.id};
    var suffix = 1;
    var id = 'profile-$suffix';
    while (existingIds.contains(id)) {
      suffix += 1;
      id = 'profile-$suffix';
    }
    final profile = defaultTerminalProfile().copyWith(
      id: id,
      name: connectionType == NewProfileConnectionType.sshSession
          ? (context.usesMobileNavigation ? '' : context.l10n.newSshProfile)
          : context.l10n.newProfileDefaultName,
    );
    if (connectionType == NewProfileConnectionType.localShell) {
      return profile;
    }
    return profile.copyWith(
      connection: const terminal.TerminalConnectionConfig.ssh(
        host: '',
        user: '',
      ),
    );
  }

  Future<bool> _saveProfileWithFeedback(
    SessionController sessionController,
    TerminalProfile profile, {
    Set<ProfileSecretField> clearSecrets = const {},
  }) async {
    final l10n = context.l10n;
    final mobileNavigation = context.usesMobileNavigation;
    final destination = _activeProfilePersistenceLabel();
    try {
      await sessionController.saveProfile(profile, clearSecrets: clearSecrets);
      _showShellSnackBar(
        mobileNavigation
            ? l10n.mobileSavedConnection(profile.name)
            : l10n.savedProfileTo(profile.name, destination),
        kind: AppNoticeKind.success,
      );
      return true;
    } on Object catch (error) {
      await _showProfileSaveFailure(
        profileName: profile.name,
        error: error,
        allowConnectOnce: false,
      );
      return false;
    }
  }

  String _activeProfilePersistenceLabel() {
    return context.l10n.localProfileStorageDestination;
  }

  Future<bool> _showProfileSaveFailure({
    required String profileName,
    required Object error,
    required bool allowConnectOnce,
    String? title,
    String? summary,
  }) async {
    if (!mounted) {
      return false;
    }
    final destination = _activeProfilePersistenceLabel();
    return await showDialog<bool>(
          context: context,
          animationStyle: appDialogAnimation(context),
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            key: const Key('profile-save-failure-dialog'),
            title: Text(title ?? dialogContext.l10n.profileWasNotSaved),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary ??
                      dialogContext.l10n.profileNotWritten(
                        profileName,
                        destination,
                      ),
                ),
                const SizedBox(height: 12),
                Text(
                  _profileSaveFailureMessage(error, dialogContext.l10n),
                  key: const Key('profile-save-failure-message'),
                ),
                if (allowConnectOnce) ...[
                  const SizedBox(height: 12),
                  Text(dialogContext.l10n.profileSaveFailureConnectOnceHelp),
                ],
              ],
            ),
            actions: [
              TextButton(
                key: const Key('profile-save-failure-cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  allowConnectOnce
                      ? dialogContext.l10n.cancelConnection
                      : dialogContext.l10n.ok,
                ),
              ),
              if (allowConnectOnce)
                FilledButton(
                  key: const Key('profile-save-failure-connect-once'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(dialogContext.l10n.connectOnceWithoutSaving),
                ),
            ],
          ),
        ) ??
        false;
  }

  String _profileSaveFailureMessage(Object error, AppLocalizations l10n) {
    return switch (error) {
      DataApiRevisionConflictException() => l10n.profilesChangedElsewhere,
      DataApiAuthenticationRequiredException() =>
        l10n.remoteServiceAuthenticationExpired,
      DataApiTimeoutException() => l10n.remoteServiceTimeout,
      DataApiRequestException(:final statusCode, :final code, :final message) =>
        l10n.remoteServiceRejectedSave(statusCode, code, message),
      DataApiProtocolException(:final message) =>
        l10n.remoteServiceInvalidResponse(message),
      CustomSshProfileConfigurationUnavailableException() =>
        l10n.persistentSshProfilesRequireService,
      _ => l10n.saveFailed(error.toString()),
    };
  }

  ShellActionProductionRuntimeAdapter _buildScopedProductionActionAdapter({
    required Set<String> requiredActionNames,
    required ShellActionProductionCallbacks callbacks,
  }) {
    return ShellActionProductionRuntimeAdapter.fromCallbacks(
      actionSet: ShellActionProductionActionSet(
        requiredActionNames: requiredActionNames,
      ),
      callbacks: callbacks,
    );
  }
}
