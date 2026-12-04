import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_ui.dart';
import 'profile_models.dart';

sealed class ProfilesSheetResult {
  const ProfilesSheetResult();
}

final class OpenProfileResult extends ProfilesSheetResult {
  const OpenProfileResult(this.profile);

  final TerminalProfile profile;
}

final class EditProfileResult extends ProfilesSheetResult {
  const EditProfileResult(this.profile);

  final TerminalProfile profile;
}

final class CreateProfileResult extends ProfilesSheetResult {
  const CreateProfileResult(this.connectionType);

  final NewProfileConnectionType connectionType;
}

enum NewProfileConnectionType { localShell, sshSession }

final class DeleteProfileResult extends ProfilesSheetResult {
  const DeleteProfileResult(this.profile);

  final TerminalProfile profile;
}

class ProfilesSheet extends StatefulWidget {
  const ProfilesSheet({
    super.key,
    required this.profiles,
    required this.effectiveDefaultProfileId,
    this.localShellProfilesEnabled = true,
    this.customSshProfilesEnabled = true,
  });

  final List<TerminalProfile> profiles;
  final String? effectiveDefaultProfileId;
  final bool localShellProfilesEnabled;
  final bool customSshProfilesEnabled;

  @override
  State<ProfilesSheet> createState() => _ProfilesSheetState();
}

class _ProfilesSheetState extends State<ProfilesSheet> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedProfileId;
  final GlobalKey _selectedRow = GlobalKey();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TerminalProfile> get _filteredProfiles {
    final normalizedQuery = _query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) {
      return widget.profiles
          .where(_profileTypeIsAvailable)
          .toList(growable: false);
    }
    return [
      for (final profile in widget.profiles)
        if (_profileTypeIsAvailable(profile) &&
            _profileMatchesQuery(profile, normalizedQuery))
          profile,
    ];
  }

  bool get _canCreateProfile =>
      widget.localShellProfilesEnabled || widget.customSshProfilesEnabled;

  bool _profileTypeIsAvailable(TerminalProfile profile) => profile.isSsh
      ? widget.customSshProfilesEnabled
      : widget.localShellProfilesEnabled;

  String get _sheetDescription {
    if (!widget.localShellProfilesEnabled && !widget.customSshProfilesEnabled) {
      return context.l10n.savedSshProfilesRequireRemote;
    }
    if (!widget.localShellProfilesEnabled) {
      return context.l10n.openSavedSshOrEdit;
    }
    return context.l10n.openSavedProfileOrEdit;
  }

  String get _emptyTitle {
    if (_query.trim().isNotEmpty) {
      return context.usesMobileNavigation
          ? context.l10n.mobileNoMatchingConnections
          : context.l10n.noMatchingProfiles;
    }
    if (!widget.localShellProfilesEnabled && !widget.customSshProfilesEnabled) {
      return context.l10n.noSavedProfiles;
    }
    if (!widget.localShellProfilesEnabled) {
      return context.usesMobileNavigation
          ? context.l10n.mobileNoConnections
          : context.l10n.noSshProfilesYet;
    }
    return context.l10n.noProfilesYet;
  }

  String get _emptyMessage {
    if (_query.trim().isNotEmpty) {
      return context.l10n.tryDifferentProfileSearch;
    }
    if (!widget.localShellProfilesEnabled && !widget.customSshProfilesEnabled) {
      return context.l10n.connectRemoteToCreateSyncSsh;
    }
    if (!widget.localShellProfilesEnabled) {
      return context.usesMobileNavigation
          ? context.l10n.mobileConnectionHelp
          : context.l10n.createSshProfileToConnect;
    }
    return context.l10n.createProfileToCustomize;
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.macOS) {
      return _buildDesktop(context);
    }
    final palette = context.appTheme;
    final filteredProfiles = _filteredProfiles;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final animationDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);
    return Semantics(
      label: context.usesMobileNavigation
          ? context.l10n.mobileManageConnections
          : context.l10n.profiles,
      container: true,
      explicitChildNodes: true,
      child: AnimatedPadding(
        duration: animationDuration,
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: Material(
          key: const Key('profiles-sheet'),
          color: palette.overlay,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(palette.radius.xl),
          ),
          elevation: 0,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compactLayout =
                  context.usesTouchControlDensity &&
                  constraints.maxHeight < 260;
              return SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    palette.spacing.xl,
                    compactLayout ? 0 : palette.spacing.lg,
                    palette.spacing.xl,
                    compactLayout ? 0 : palette.spacing.lg,
                  ),
                  child: Column(
                    mainAxisSize: compactLayout
                        ? MainAxisSize.max
                        : MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!compactLayout)
                        Center(
                          child: Container(
                            width: 32,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: palette.borderStrong,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.usesMobileNavigation
                                  ? context.l10n.mobileManageConnections
                                  : context.l10n.profiles,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Tooltip(
                            message: _canCreateProfile
                                ? (context.usesMobileNavigation
                                      ? context.l10n.newSshConnectionLower
                                      : context.l10n.createProfile)
                                : context.l10n.connectRemoteToCreateSavedSsh,
                            child: FilledButton.tonalIcon(
                              key: const Key('profiles-create'),
                              onPressed: _canCreateProfile
                                  ? _createProfile
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text(context.l10n.newAction),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AppActionButton(
                            tooltip: context.usesMobileNavigation
                                ? context.l10n.closeDialog
                                : context.l10n.closeProfiles,
                            tone: AppActionTone.ghost,
                            size: AppActionSize.dense,
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icons.close_rounded,
                          ),
                        ],
                      ),
                      if (!compactLayout && !context.usesMobileNavigation)
                        Text(
                          _sheetDescription,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: palette.textSubtle),
                        ),
                      if (_canCreateProfile || filteredProfiles.isNotEmpty) ...[
                        SizedBox(
                          height: compactLayout
                              ? palette.spacing.sm
                              : palette.spacing.md,
                        ),
                        Semantics(
                          identifier: 'profiles-search-field',
                          label: (context.usesMobileNavigation
                              ? context.l10n.mobileSearchConnections
                              : context.l10n.searchProfilesOrTags),
                          container: true,
                          explicitChildNodes: true,
                          child: TextField(
                            key: const Key('profiles-search-field'),
                            controller: _searchController,
                            autofocus: !context.usesTouchControlDensity,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search_rounded),
                              labelText: (context.usesMobileNavigation
                                  ? context.l10n.mobileSearchConnections
                                  : context.l10n.searchProfilesOrTags),
                            ),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) =>
                                FocusScope.of(context).unfocus(),
                            onTapOutside: (_) =>
                                FocusScope.of(context).unfocus(),
                            onChanged: (value) {
                              setState(() {
                                _query = value;
                              });
                            },
                          ),
                        ),
                      ],
                      if (!compactLayout) SizedBox(height: palette.spacing.md),
                      Flexible(
                        child: filteredProfiles.isEmpty
                            ? SingleChildScrollView(
                                key: const Key('profiles-empty-scroll'),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: palette.spacing.lg,
                                  ),
                                  child: AppEmptyState(
                                    title: _emptyTitle,
                                    message: _emptyMessage,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: filteredProfiles.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final profile = filteredProfiles[index];
                                  final isDefault =
                                      profile.id ==
                                      widget.effectiveDefaultProfileId;
                                  final summary = _profileSummary(
                                    profile,
                                    isDefault: isDefault,
                                  );
                                  return ListTile(
                                    key: Key('profile-entry-${profile.id}'),
                                    title: Text(
                                      profile.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: palette.textPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    subtitle: _ProfileEntrySubtitle(
                                      summary: summary,
                                      tags: profile.tags,
                                    ),
                                    trailing: context.usesMobileNavigation
                                        ? PopupMenuButton<ProfilesSheetResult>(
                                            key: Key(
                                              'profile-actions-${profile.id}',
                                            ),
                                            tooltip: context.l10n.mobileMore,
                                            icon: const Icon(
                                              Icons.more_horiz_rounded,
                                            ),
                                            onSelected: (result) =>
                                                Navigator.of(
                                                  context,
                                                ).pop(result),
                                            itemBuilder: (context) => [
                                              PopupMenuItem(
                                                value: EditProfileResult(
                                                  profile,
                                                ),
                                                child: Text(
                                                  context.l10n.editNamedItem(
                                                    profile.name,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: DeleteProfileResult(
                                                  profile,
                                                ),
                                                enabled:
                                                    widget.profiles.length > 1,
                                                child: Text(
                                                  context.l10n.deleteNamedItem(
                                                    profile.name,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              AppActionButton(
                                                tooltip: context.l10n
                                                    .editNamedItem(
                                                      profile.name,
                                                    ),
                                                tone: AppActionTone.ghost,
                                                size: AppActionSize.dense,
                                                onPressed: () =>
                                                    Navigator.of(context).pop(
                                                      EditProfileResult(
                                                        profile,
                                                      ),
                                                    ),
                                                icon: Icons.edit_outlined,
                                              ),
                                              AppActionButton(
                                                tooltip: context.l10n
                                                    .deleteNamedItem(
                                                      profile.name,
                                                    ),
                                                tone: AppActionTone.ghost,
                                                size: AppActionSize.dense,
                                                onPressed:
                                                    widget.profiles.length <= 1
                                                    ? null
                                                    : () =>
                                                          Navigator.of(
                                                            context,
                                                          ).pop(
                                                            DeleteProfileResult(
                                                              profile,
                                                            ),
                                                          ),
                                                icon: Icons
                                                    .delete_outline_rounded,
                                              ),
                                            ],
                                          ),
                                    onTap: () => Navigator.of(
                                      context,
                                    ).pop(OpenProfileResult(profile)),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final profiles = _filteredProfiles;
    final selected =
        profiles.where((p) => p.id == _selectedProfileId).firstOrNull ??
        profiles.firstOrNull;
    final colors = Theme.of(context).colorScheme;
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    void open() {
      if (selected != null) {
        Navigator.of(context).pop(OpenProfileResult(selected));
      }
    }

    final list = Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is KeyUpEvent || profiles.isEmpty) {
                return KeyEventResult.ignored;
              }
              final key = event.logicalKey;
              if (key != LogicalKeyboardKey.arrowUp &&
                  key != LogicalKeyboardKey.arrowDown) {
                return KeyEventResult.ignored;
              }
              final i =
                  (profiles.indexOf(selected!) +
                          (key == LogicalKeyboardKey.arrowUp ? -1 : 1))
                      .clamp(0, profiles.length - 1);
              setState(() => _selectedProfileId = profiles[i].id);
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                final row = _selectedRow.currentContext;
                if (row != null) {
                  await Scrollable.ensureVisible(
                    row,
                    alignmentPolicy: key == LogicalKeyboardKey.arrowUp
                        ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
                        : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
                  );
                }
              });
              return KeyEventResult.handled;
            },
            child: TextField(
              onSubmitted: (_) => open(),
              key: const Key('profiles-search-field'),
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: context.l10n.searchProfilesOrTags,
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        Expanded(
          child: profiles.isEmpty
              ? Center(child: Text(_emptyTitle))
              : ListView.builder(
                  itemCount: profiles.length,
                  itemBuilder: (context, index) {
                    final profile = profiles[index];
                    return GestureDetector(
                      key: selected?.id == profile.id ? _selectedRow : null,
                      onDoubleTap: () =>
                          Navigator.of(context).pop(OpenProfileResult(profile)),
                      child: ListTile(
                        key: Key('profile-entry-${profile.id}'),
                        selected: selected?.id == profile.id,
                        selectedTileColor: colors.primaryContainer,
                        leading: Icon(
                          profile.isSsh
                              ? Icons.dns_outlined
                              : Icons.terminal_rounded,
                        ),
                        title: Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          [
                            if (profile.isSsh)
                              '${profile.connection.user}@${profile.connection.host}'
                            else
                              profile.shell,
                            if (profile.id == widget.effectiveDefaultProfileId)
                              context.l10n.defaultProfile,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onTap: () =>
                            setState(() => _selectedProfileId = profile.id),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
    final detail = selected == null
        ? Center(child: Text(_emptyMessage))
        : SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      selected.isSsh
                          ? Icons.dns_outlined
                          : Icons.terminal_rounded,
                    ),
                    Text(
                      selected.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (selected.id == widget.effectiveDefaultProfileId)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          child: Text(
                            context.l10n.defaultProfile,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (selected.tags.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final tag in selected.tags)
                        Chip(key: Key('profile-tag-$tag'), label: Text(tag)),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      key: const Key('profiles-open-selected'),
                      onPressed: open,
                      child: Text(zh ? '打开会话' : 'Open session'),
                    ),
                    Tooltip(
                      message: context.l10n.editNamedItem(selected.name),
                      child: TextButton(
                        onPressed: () => Navigator.of(
                          context,
                        ).pop(EditProfileResult(selected)),
                        child: Text(context.l10n.editProfile),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: context.l10n.mobileMore,
                      onSelected: (_) => Navigator.of(
                        context,
                      ).pop(DeleteProfileResult(selected)),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'delete',
                          enabled: widget.profiles.length > 1,
                          child: Text(
                            context.l10n.deleteNamedItem(selected.name),
                            style: widget.profiles.length > 1
                                ? TextStyle(color: context.appTheme.danger)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                AppGroupedSection(
                  padding: const EdgeInsets.all(16),
                  separated: true,
                  children: [
                    for (final field
                        in selected.isSsh
                            ? [
                                (context.l10n.host, selected.connection.host),
                                (context.l10n.user, selected.connection.user),
                                (
                                  context.l10n.port,
                                  '${selected.connection.port}',
                                ),
                              ]
                            : [
                                (context.l10n.shell, selected.shell),
                                (
                                  zh ? '终端仿真' : 'Emulation',
                                  terminalEmulationLabel(
                                    selected.terminalEmulation,
                                  ),
                                ),
                                (
                                  context.l10n.scrollbackLines,
                                  '${selected.scrollbackLines}',
                                ),
                              ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 96,
                              child: Text(
                                field.$1,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: SelectableText(
                                field.$2,
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): open,
      },
      child: Material(
        key: const Key('profiles-sheet'),
        color: colors.surface,

        child: SizedBox(
          height: (MediaQuery.sizeOf(context).height * .72).clamp(280, 460),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.profiles,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    FilledButton.icon(
                      key: const Key('profiles-create'),
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.disabled)
                              ? null
                              : colors.primary,
                        ),
                        foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.disabled)
                              ? null
                              : colors.onPrimary,
                        ),
                        side: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.focused)
                              ? BorderSide(
                                  color: context.appTheme.focusRing,
                                  width: 2,
                                )
                              : BorderSide.none,
                        ),
                      ),
                      onPressed: _canCreateProfile ? _createProfile : null,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(context.l10n.newAction),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: context.l10n.closeProfiles,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth >= 640
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(width: 280, child: list),
                            const VerticalDivider(width: 1),
                            Expanded(child: detail),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(child: list),
                            Expanded(child: detail),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createProfile() async {
    if (!widget.localShellProfilesEnabled && widget.customSshProfilesEnabled) {
      Navigator.of(
        context,
      ).pop(const CreateProfileResult(NewProfileConnectionType.sshSession));
      return;
    }
    final connectionType = await showDialog<NewProfileConnectionType>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(dialogContext.l10n.newProfile),
        children: [
          if (widget.localShellProfilesEnabled)
            SimpleDialogOption(
              key: const Key('profiles-create-local'),
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(NewProfileConnectionType.localShell),
              child: ListTile(
                leading: const Icon(Icons.terminal_rounded),
                title: Text(dialogContext.l10n.localShell),
                subtitle: Text(dialogContext.l10n.runShellOnDevice),
              ),
            ),
          if (widget.customSshProfilesEnabled)
            SimpleDialogOption(
              key: const Key('profiles-create-ssh'),
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(NewProfileConnectionType.sshSession),
              child: ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: Text(dialogContext.l10n.sshSession),
                subtitle: Text(dialogContext.l10n.connectRemoteHost),
              ),
            ),
        ],
      ),
    );
    if (!mounted || connectionType == null) {
      return;
    }
    Navigator.of(context).pop(CreateProfileResult(connectionType));
  }

  String _profileSummary(TerminalProfile profile, {required bool isDefault}) {
    final base = profile.isSsh
        ? 'SSH • ${profile.connection.user}@${profile.connection.host}:${profile.connection.port}'
        : '${profile.shell} • ${terminalEmulationLabel(profile.terminalEmulation)} • ${context.l10n.scrollbackLineCount(profile.scrollbackLines)}';
    return isDefault ? '$base • ${context.l10n.defaultProfile}' : base;
  }

  bool _profileMatchesQuery(TerminalProfile profile, String query) {
    if (profile.name.toLowerCase().contains(query) ||
        profile.shell.toLowerCase().contains(query) ||
        profile.connection.host.toLowerCase().contains(query) ||
        profile.connection.user.toLowerCase().contains(query)) {
      return true;
    }
    return profile.tags.any((tag) => tag.toLowerCase().contains(query));
  }
}

class _ProfileEntrySubtitle extends StatelessWidget {
  const _ProfileEntrySubtitle({required this.summary, required this.tags});

  final String summary;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final summaryStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: palette.textMuted);
    if (tags.isEmpty) {
      return Text(summary, style: summaryStyle);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(summary, style: summaryStyle),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in tags)
              DecoratedBox(
                key: Key('profile-tag-$tag'),
                decoration: BoxDecoration(
                  color: palette.panel,
                  border: Border.all(color: palette.border),
                  borderRadius: BorderRadius.circular(palette.radius.sm),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Text(
                    tag,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
