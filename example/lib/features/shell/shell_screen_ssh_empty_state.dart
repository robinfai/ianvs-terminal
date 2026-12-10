part of 'shell_screen.dart';

class _SshOnlyShellEmptyState extends StatelessWidget {
  const _SshOnlyShellEmptyState({
    super.key,
    required this.palette,
    required this.profiles,
    required this.onOpenProfile,
    required this.onCreateProfile,
    this.sessions = const [],
    this.activeSessionId,
    this.liveReconnections = const {},
    this.protectedSessionIds = const {},
    this.onResumeSession,
    this.onReconnectSession,
    this.onCloseSession,
    this.onClearDisconnected,
    this.onManageProfiles,
  });

  final AppThemeTokens palette;
  final List<TerminalProfile> profiles;
  final ValueChanged<TerminalProfile> onOpenProfile;
  final VoidCallback? onCreateProfile;
  final List<TerminalTab> sessions;
  final String? activeSessionId;
  final Map<String, String> liveReconnections;
  final Set<String> protectedSessionIds;
  final ValueChanged<String>? onResumeSession;
  final ValueChanged<String>? onReconnectSession;
  final ValueChanged<String>? onCloseSession;
  final VoidCallback? onClearDisconnected;
  final VoidCallback? onManageProfiles;

  @override
  Widget build(BuildContext context) {
    final sshProfiles = profiles
        .where((profile) => profile.isSsh)
        .toList(growable: false);
    if (context.usesMobileNavigation) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final keyboardVisible =
              constraints.maxHeight < 200 ||
              MediaQuery.viewInsetsOf(context).bottom > 0;
          final actions = SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: _buildCreateButton(context),
            ),
          );
          return Material(
            key: const Key('ios-ssh-profile-empty-state'),
            color: context.groupedBackground,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        key: const Key('ios-ssh-profile-list'),
                        padding: const EdgeInsets.all(20),
                        children: [
                          if (sessions.isNotEmpty) ...[
                            MobileSessionList(
                              tabs: sessions,
                              activeSessionId: activeSessionId,
                              liveReconnections: liveReconnections,
                              protectedSessionIds: protectedSessionIds,
                              onSelect: (pane) =>
                                  onResumeSession?.call(pane.sessionId),
                              onReconnect: (pane) =>
                                  onReconnectSession?.call(pane.sessionId),
                              onDisconnect: (pane) =>
                                  onCloseSession?.call(pane.sessionId),
                              onRemove: (pane) =>
                                  onCloseSession?.call(pane.sessionId),
                              onClearDisconnected: () =>
                                  onClearDisconnected?.call(),
                            ),
                            const SizedBox(height: 24),
                          ],
                          if (onManageProfiles != null &&
                              sshProfiles.isNotEmpty)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    Localizations.localeOf(
                                              context,
                                            ).languageCode ==
                                            'zh'
                                        ? '连接'
                                        : 'Connections',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                                Flexible(
                                  child: TextButton(
                                    key: const Key('mobile-manage-connections'),
                                    onPressed: onManageProfiles,
                                    child: Text(
                                      context.l10n.mobileManageConnections,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (sshProfiles.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: AppGroupedSection(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      children: [
                                        Icon(
                                          AppIcons.server,
                                          size: 32,
                                          color: palette.textMuted,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          context.l10n.mobileConnectionHelp,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodyLarge,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (sshProfiles.isNotEmpty)
                            AppGroupedSection(
                              separated: true,
                              children: [
                                for (final profile in sshProfiles)
                                  _profileTile(context, profile),
                              ],
                            ),
                          if (keyboardVisible) actions,
                        ],
                      ),
                    ),
                    if (!keyboardVisible) actions,
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
    return DecoratedBox(
      key: const Key('ios-ssh-profile-empty-state'),
      decoration: BoxDecoration(
        color: palette.terminalSurface,
        border: Border(top: BorderSide(color: palette.terminalFrame)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compactHeight = constraints.maxHeight < 320;
              if (compactHeight) {
                return SingleChildScrollView(
                  key: const Key('ios-ssh-empty-state-scroll'),
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(context, sshProfiles, compact: true),
                      const SizedBox(height: 12),
                      _buildCompactProfiles(context, sshProfiles),
                      const SizedBox(height: 12),
                      _buildCreateButton(context),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context, sshProfiles),
                    const SizedBox(height: 20),
                    Expanded(
                      child: _buildRegularProfiles(context, sshProfiles),
                    ),
                    const SizedBox(height: 16),
                    _buildCreateButton(context),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    List<TerminalProfile> sshProfiles, {
    bool compact = false,
  }) {
    final title = Text(
      context.l10n.connectWithSsh,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (compact)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_outlined, size: 28, color: palette.accent),
              const SizedBox(width: 10),
              Flexible(child: title),
            ],
          )
        else ...[
          Icon(Icons.cloud_outlined, size: 40, color: palette.accent),
          const SizedBox(height: 12),
          title,
        ],
        const SizedBox(height: 8),
        Text(
          sshProfiles.isEmpty
              ? context.l10n.createSshConnectionFirstTab
              : context.l10n.chooseSavedProfileForTab,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: palette.textSubtle),
        ),
        const SizedBox(height: 4),
        Text(
          context.l10n.localSessionsUnavailableOnIphone,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
        ),
      ],
    );
  }

  Widget _buildRegularProfiles(
    BuildContext context,
    List<TerminalProfile> sshProfiles,
  ) {
    if (sshProfiles.isEmpty) {
      return Center(child: _emptyProfilesLabel(context));
    }
    return ListView.separated(
      key: const Key('ios-ssh-profile-list'),
      itemCount: sshProfiles.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) =>
          _profileTile(context, sshProfiles[index]),
    );
  }

  Widget _buildCompactProfiles(
    BuildContext context,
    List<TerminalProfile> sshProfiles,
  ) {
    if (sshProfiles.isEmpty) {
      return _emptyProfilesLabel(context);
    }
    return Column(
      key: const Key('ios-ssh-profile-list'),
      children: [
        for (var index = 0; index < sshProfiles.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          _profileTile(context, sshProfiles[index]),
        ],
      ],
    );
  }

  Widget _emptyProfilesLabel(BuildContext context) {
    return Text(
      context.l10n.noSshProfilesYet,
      key: const Key('ios-ssh-empty-profile-list'),
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: palette.textMuted),
    );
  }

  Widget _profileTile(BuildContext context, TerminalProfile profile) {
    final connection = profile.connection;
    return Material(
      color: context.usesAppleGroups ? context.groupedSurface : palette.panel,
      borderRadius: BorderRadius.circular(palette.radius.lg),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: Key('ios-ssh-empty-profile-${profile.id}'),
        minTileHeight: 72,
        leading: Icon(Icons.dns_outlined, color: palette.accent),
        title: Text(
          profile.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${connection.user}@${connection.host}:${connection.port}',
          style: TextStyle(fontSize: 15, color: palette.textSubtle),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => onOpenProfile(profile),
      ),
    );
  }

  Widget _buildCreateButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: FilledButton.icon(
          key: const Key('ios-ssh-create-profile'),
          style: FilledButton.styleFrom(
            // This is always a primary action, never a tonal button.
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            iconColor: colors.onPrimary,
            minimumSize: const Size(200, 48),
            shape: const StadiumBorder(),
          ),
          onPressed: onCreateProfile,
          icon: const Icon(Icons.add_rounded),
          label: Text(context.l10n.newSshConnection),
        ),
      ),
    );
  }
}

extension _ShellSshConnectionsHome on _ShellScreenState {
  Widget _buildSshConnectionsHome(
    SessionController sessionController,
    AppThemeTokens palette, {
    required bool mobileNavigation,
  }) => Consumer(
    builder: (context, ref, _) {
      final state = ref.watch(sessionControllerProvider);
      return _SshOnlyShellEmptyState(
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
        onOpenProfile: (profile) =>
            _createSession(sessionController, profile, returningToLayout: true),
        onCreateProfile: () =>
            unawaited(_openSshProfileCreator(sessionController, _sessionState)),
      );
    },
  );
}
