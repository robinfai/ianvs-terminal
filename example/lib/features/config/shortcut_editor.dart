import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_ui.dart';
import '../shell/shell_action_registry.dart';
import 'local_terminal_config_models.dart';
import 'local_terminal_keybinding_resolver.dart';

const List<TerminalKeyBindingScope> editableTerminalShortcutScopes = [
  TerminalKeyBindingScope.focusedApp,
  TerminalKeyBindingScope.terminalFocused,
];

class LocalTerminalShortcutFormatter {
  const LocalTerminalShortcutFormatter._();

  static String actionLabel(
    AppLocalizations l10n,
    TerminalActionDescriptor descriptor, {
    bool mobile = false,
  }) => mobile && descriptor.id == TerminalActionId.profiles
      ? l10n.mobileManageConnections
      : l10n.terminalActionName(descriptor.label);

  static String categoryLabel(
    AppLocalizations l10n,
    TerminalActionCategory category,
  ) {
    return switch (category) {
      TerminalActionCategory.app => l10n.appCategory,
      TerminalActionCategory.session => l10n.sessionCategory,
      TerminalActionCategory.replay => l10n.replayCategory,
      TerminalActionCategory.pane => l10n.paneCategory,
      TerminalActionCategory.layout => l10n.layoutCategory,
      TerminalActionCategory.navigation => l10n.navigationCategory,
      TerminalActionCategory.integration => l10n.integrationCategory,
    };
  }

  static String scopeLabel(
    AppLocalizations l10n,
    TerminalKeyBindingScope scope,
  ) {
    return switch (scope) {
      TerminalKeyBindingScope.focusedApp => l10n.appFocused,
      TerminalKeyBindingScope.terminalFocused => l10n.terminalFocused,
      TerminalKeyBindingScope.global => l10n.appWideFallback,
      TerminalKeyBindingScope.commandPaletteOpen => l10n.commandMenuOpen,
    };
  }

  static String bindingLabel(LocalTerminalKeyBinding binding) {
    final parts = <String>[
      if (binding.control) '⌃',
      if (binding.alt) '⌥',
      if (binding.shift) '⇧',
      if (binding.meta) '⌘',
      _keyLabel(binding.key),
    ];
    return parts.join();
  }

  static String resolvedBindingLabel(
    AppLocalizations l10n,
    TerminalActionId actionId,
    LocalTerminalKeybindingsConfig config,
  ) {
    final binding = currentBinding(actionId, config);
    return binding == null ? l10n.notAssigned : bindingLabel(binding);
  }

  static LocalTerminalKeyBinding? currentBinding(
    TerminalActionId actionId,
    LocalTerminalKeybindingsConfig config,
  ) {
    if (config.disabledDefaultActions.contains(actionId)) {
      return null;
    }
    final override = config.overrides[actionId];
    if (override != null) {
      if (!override.enabled) {
        return null;
      }
      if (override.binding != null) {
        return override.binding;
      }
    }
    final defaultBinding =
        ShellActionRegistry.actions[actionId]?.defaultKeyBinding;
    if (defaultBinding == null) {
      return null;
    }
    return LocalTerminalKeyBinding(
      scope: defaultBinding.scope,
      key: defaultBinding.key.debugName ?? defaultBinding.key.keyLabel,
      meta: defaultBinding.meta,
      control: defaultBinding.control,
      shift: defaultBinding.shift,
      alt: defaultBinding.alt,
    );
  }

  static String _keyLabel(String raw) {
    final normalized = raw.trim();
    if (normalized.startsWith('Key ') && normalized.length > 4) {
      return normalized.substring(4).toUpperCase();
    }
    return switch (normalized.toLowerCase()) {
      'space' => 'Space',
      'arrow up' => '↑',
      'arrow down' => '↓',
      'arrow left' => '←',
      'arrow right' => '→',
      'comma' => ',',
      'period' => '.',
      'semicolon' => ';',
      'slash' => '/',
      'backslash' => r'\',
      'bracket left' => '[',
      'bracket right' => ']',
      'minus' => '-',
      'equal' => '=',
      _ => normalized,
    };
  }
}

class ShortcutEditorPanel extends StatefulWidget {
  const ShortcutEditorPanel({
    super.key,
    required this.config,
    required this.onChanged,
    this.expandList = false,
    this.showHeader = true,
    this.header,
    this.showRestoreAction = true,
  });

  final LocalTerminalKeybindingsConfig config;
  final ValueChanged<LocalTerminalKeybindingsConfig> onChanged;
  final bool expandList;
  final bool showHeader;
  final Widget? header;
  final bool showRestoreAction;

  @override
  State<ShortcutEditorPanel> createState() => _ShortcutEditorPanelState();
}

class _ShortcutEditorPanelState extends State<ShortcutEditorPanel> {
  final TextEditingController _filterController = TextEditingController();
  final ScrollController _listScrollController = ScrollController();
  TerminalActionCategory? _category;

  @override
  void dispose() {
    _filterController.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  List<TerminalActionDescriptor> get _visibleActions {
    final query = _filterController.text.trim().toLowerCase();
    final actions = ShellActionRegistry.actions.values
        .where((descriptor) {
          if (context.usesMobileNavigation &&
              const {
                TerminalActionId.exportDiagnostics,
                TerminalActionId.openTerminalAtFolder,
                TerminalActionId.focusNextPane,
                TerminalActionId.focusPreviousPane,
                TerminalActionId.closePane,
                TerminalActionId.reopenClosedPane,
                TerminalActionId.requestQuitConfirmation,
                TerminalActionId.splitRight,
                TerminalActionId.splitDown,
                TerminalActionId.resizePane,
                TerminalActionId.swapPane,
                TerminalActionId.zoomPane,
                TerminalActionId.duplicateCurrentCwd,
              }.contains(descriptor.id)) {
            return false;
          }
          if (!ShellActionRegistry.hasUserEntryPoint(descriptor.id) ||
              descriptor.id == TerminalActionId.activateTab) {
            return false;
          }
          if (_category != null && descriptor.category != _category) {
            return false;
          }
          if (query.isEmpty) {
            return true;
          }
          final label = LocalTerminalShortcutFormatter.actionLabel(
            context.l10n,
            descriptor,
            mobile: context.usesMobileNavigation,
          );
          return '$label ${descriptor.label} ${descriptor.category.name}'
              .toLowerCase()
              .contains(query);
        })
        .toList(growable: false);
    actions.sort((left, right) {
      final categoryOrder = left.category.index.compareTo(right.category.index);
      if (categoryOrder != 0) {
        return categoryOrder;
      }
      return LocalTerminalShortcutFormatter.actionLabel(
        context.l10n,
        left,
      ).compareTo(
        LocalTerminalShortcutFormatter.actionLabel(context.l10n, right),
      );
    });
    return actions;
  }

  List<ResolvedLocalTerminalKeyBindingConflict> get _conflicts {
    return LocalTerminalKeyBindingResolver.conflicts(
      LocalTerminalKeyBindingResolver.resolve(config: widget.config),
    );
  }

  Set<TerminalActionId> get _conflictingActionIds {
    return {for (final conflict in _conflicts) ...conflict.actionIds};
  }

  bool _isCustomized(TerminalActionId actionId) {
    return widget.config.disabledDefaultActions.contains(actionId) ||
        widget.config.overrides.containsKey(actionId);
  }

  void _setBinding(TerminalActionId actionId, LocalTerminalKeyBinding binding) {
    final disabled = <TerminalActionId>{...widget.config.disabledDefaultActions}
      ..remove(actionId);
    final overrides = <TerminalActionId, LocalTerminalKeyBindingOverride>{
      ...widget.config.overrides,
      actionId: LocalTerminalKeyBindingOverride(binding: binding),
    };
    widget.onChanged(
      widget.config.copyWith(
        disabledDefaultActions: Set.unmodifiable(disabled),
        overrides: Map.unmodifiable(overrides),
      ),
    );
  }

  void _disableBinding(TerminalActionId actionId) {
    final disabled = <TerminalActionId>{...widget.config.disabledDefaultActions}
      ..remove(actionId);
    final overrides = <TerminalActionId, LocalTerminalKeyBindingOverride>{
      ...widget.config.overrides,
      actionId: const LocalTerminalKeyBindingOverride(enabled: false),
    };
    widget.onChanged(
      widget.config.copyWith(
        disabledDefaultActions: Set.unmodifiable(disabled),
        overrides: Map.unmodifiable(overrides),
      ),
    );
  }

  void _restoreBinding(TerminalActionId actionId) {
    final disabled = <TerminalActionId>{...widget.config.disabledDefaultActions}
      ..remove(actionId);
    final overrides = <TerminalActionId, LocalTerminalKeyBindingOverride>{
      ...widget.config.overrides,
    }..remove(actionId);
    widget.onChanged(
      widget.config.copyWith(
        disabledDefaultActions: Set.unmodifiable(disabled),
        overrides: Map.unmodifiable(overrides),
      ),
    );
  }

  Future<void> _editBinding(TerminalActionDescriptor descriptor) async {
    final current = LocalTerminalShortcutFormatter.currentBinding(
      descriptor.id,
      widget.config,
    );
    final result = await showDialog<_ShortcutCaptureResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _ShortcutCaptureDialog(
        actionLabel: LocalTerminalShortcutFormatter.actionLabel(
          context.l10n,
          descriptor,
          mobile: context.usesMobileNavigation,
        ),
        initialBinding: current,
        allowRestore:
            context.usesMobileNavigation && _isCustomized(descriptor.id),
        suggestedScope:
            descriptor.defaultKeyBinding?.scope ??
            (descriptor.requiresActiveSession
                ? TerminalKeyBindingScope.terminalFocused
                : TerminalKeyBindingScope.focusedApp),
      ),
    );
    if (!mounted || result == null) {
      return;
    }
    if (result.restore) {
      _restoreBinding(descriptor.id);
      return;
    }
    if (result.clear) {
      _disableBinding(descriptor.id);
      return;
    }
    final binding = result.binding;
    if (binding != null) {
      _setBinding(descriptor.id, binding);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final conflicts = _conflicts;
    final conflictingActionIds = _conflictingActionIds;
    final visibleActions = _visibleActions;
    final hasCustomizations =
        widget.config.disabledDefaultActions.isNotEmpty ||
        widget.config.overrides.isNotEmpty;

    final toolbar = LayoutBuilder(
      builder: (context, constraints) {
        final search = Semantics(
          label: context.l10n.filterShortcutActions,
          container: true,
          explicitChildNodes: true,
          child: TextField(
            key: const Key('shortcut-editor-filter'),
            controller: _filterController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: context.l10n.filterActions,
            ),
            onChanged: (_) => setState(() {}),
          ),
        );
        final category = Semantics(
          label: context.l10n.category,
          container: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppDropdownFormField<TerminalActionCategory?>(
                key: const Key('shortcut-editor-category'),
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  DropdownMenuItem<TerminalActionCategory?>(
                    value: null,
                    child: Text(context.l10n.allActions),
                  ),
                  for (final value in TerminalActionCategory.values)
                    DropdownMenuItem<TerminalActionCategory?>(
                      value: value,
                      child: Text(
                        LocalTerminalShortcutFormatter.categoryLabel(
                          context.l10n,
                          value,
                        ),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _category = value),
              ),
            ],
          ),
        );
        final restore = AppActionButton(
          buttonKey: const Key('shortcut-editor-restore-all'),
          tone: AppActionTone.ghost,
          size: AppActionSize.compact,
          icon: AppIcons.reset,
          tooltip: context.l10n.restoreAllDefaults,
          onPressed: hasCustomizations
              ? () => widget.onChanged(const LocalTerminalKeybindingsConfig())
              : null,
        );
        final largeText = MediaQuery.textScalerOf(context).scale(13) / 13 > 1.3;
        if (constraints.maxWidth < 480 || largeText) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              search,
              SizedBox(height: theme.spacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: category),
                  if (widget.showRestoreAction) ...[
                    SizedBox(width: theme.spacing.lg),
                    restore,
                  ],
                ],
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(flex: 5, child: search),
            SizedBox(width: theme.spacing.lg),
            Expanded(flex: 3, child: category),
            if (widget.showRestoreAction) ...[
              SizedBox(width: theme.spacing.lg),
              restore,
            ],
          ],
        );
      },
    );

    final list = Material(
      key: const Key('shortcut-editor-list-panel'),
      color: context.groupedSurface,
      borderRadius: BorderRadius.circular(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(theme.radius.md),
        child: visibleActions.isEmpty
            ? AppEmptyState(
                title: context.l10n.noMatchingActions,
                message: context.l10n.tryAnotherActionOrCategory,
              )
            : Column(
                children: [
                  const _ShortcutListHeader(),
                  Divider(height: 1, color: theme.border),
                  Expanded(
                    child: Scrollbar(
                      controller: _listScrollController,
                      thumbVisibility: !context.usesMobileNavigation,
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(
                          context,
                        ).copyWith(scrollbars: false),
                        child: ListView.separated(
                          padding: const EdgeInsets.only(bottom: 16, right: 8),
                          key: const Key('shortcut-editor-list'),
                          controller: _listScrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: visibleActions.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: theme.border),
                          itemBuilder: (context, index) {
                            final descriptor = visibleActions[index];
                            return _ShortcutActionRow(
                              descriptor: descriptor,
                              config: widget.config,
                              customized: _isCustomized(descriptor.id),
                              conflicted: conflictingActionIds.contains(
                                descriptor.id,
                              ),
                              onEdit: () => _editBinding(descriptor),
                              onDisable: () => _disableBinding(descriptor.id),
                              onRestore: () => _restoreBinding(descriptor.id),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    final fixedContent = <Widget>[
      if (widget.header != null) ...[
        widget.header!,
        SizedBox(height: theme.spacing.xl),
      ],
      if (widget.header == null && widget.showHeader) ...[
        AppSectionHeader(
          title: context.l10n.keyboardShortcuts,
          description: context.l10n.keyboardShortcutsDescription,
        ),
        SizedBox(height: theme.spacing.sm),
      ],
      if (context.usesMobileNavigation) ...[
        Text(
          context.l10n.mobileExternalKeyboardHelp,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
        ),
        SizedBox(height: theme.spacing.sm),
      ],
      toolbar,
      if (conflicts.isNotEmpty) ...[
        SizedBox(height: theme.spacing.sm),
        _ShortcutConflictSummary(conflicts: conflicts),
      ],
      SizedBox(
        height: context.usesMobileNavigation
            ? theme.spacing.sm
            : theme.spacing.xl,
      ),
    ];

    Widget scrollingEditor() {
      // Filters scroll with results when text scaling or limited window height
      // leaves too little room for a fixed toolbar and a separate list.
      return CustomScrollView(
        key: const Key('shortcut-editor-list'),
        controller: _listScrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fixedContent,
            ),
          ),
          if (visibleActions.isEmpty)
            SliverToBoxAdapter(
              child: AppEmptyState(
                title: context.l10n.noMatchingActions,
                message: context.l10n.tryAnotherActionOrCategory,
              ),
            ),
          SliverList.separated(
            itemCount: visibleActions.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: theme.border),
            itemBuilder: (context, index) {
              final descriptor = visibleActions[index];
              return _ShortcutActionRow(
                descriptor: descriptor,
                config: widget.config,
                customized: _isCustomized(descriptor.id),
                conflicted: conflictingActionIds.contains(descriptor.id),
                onEdit: () => _editBinding(descriptor),
                onDisable: () => _disableBinding(descriptor.id),
                onRestore: () => _restoreBinding(descriptor.id),
              );
            },
          ),
        ],
      );
    }

    if (widget.expandList) {
      return LayoutBuilder(
        builder: (context, constraints) {
          if (context.usesTouchControlDensity ||
              constraints.maxHeight < 360 ||
              MediaQuery.textScalerOf(context).scale(13) > 17) {
            return scrollingEditor();
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...fixedContent,
              Expanded(child: list),
            ],
          );
        },
      );
    }
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...fixedContent,
          SizedBox(height: 360, child: list),
        ],
      ),
    );
  }
}

class _ShortcutConflictSummary extends StatelessWidget {
  const _ShortcutConflictSummary({required this.conflicts});

  final List<ResolvedLocalTerminalKeyBindingConflict> conflicts;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      key: const Key('shortcut-editor-conflict-summary'),
      liveRegion: true,
      container: true,
      label: context.l10n.shortcutConflictSummary(conflicts.length),
      child: AppPanel(
        tone: AppPanelTone.danger,
        padding: EdgeInsets.all(theme.spacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, color: theme.danger),
            SizedBox(width: theme.spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.resolveShortcutConflicts,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: theme.spacing.xs),
                  for (final conflict in conflicts)
                    Text(
                      _conflictDescription(context, conflict),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _conflictDescription(
    BuildContext context,
    ResolvedLocalTerminalKeyBindingConflict conflict,
  ) {
    final labels =
        conflict.actionIds
            .map((actionId) => ShellActionRegistry.actions[actionId])
            .whereType<TerminalActionDescriptor>()
            .map(
              (descriptor) => LocalTerminalShortcutFormatter.actionLabel(
                context.l10n,
                descriptor,
              ),
            )
            .toList(growable: false)
          ..sort();
    final resolved = LocalTerminalKeyBinding(
      scope: _scopeFromSignature(conflict.signature),
      key: conflict.signature.split('+').last,
      meta: conflict.signature.contains('+meta+'),
      control: conflict.signature.contains('+control+'),
      shift: conflict.signature.contains('+shift+'),
      alt: conflict.signature.contains('+alt+'),
    );
    return '${LocalTerminalShortcutFormatter.bindingLabel(resolved)} · ${labels.join(context.l10n.listAndSeparator)}';
  }

  TerminalKeyBindingScope _scopeFromSignature(String signature) {
    final scopeName = signature.split('+').first;
    return TerminalKeyBindingScope.values.firstWhere(
      (scope) => scope.name == scopeName,
      orElse: () => TerminalKeyBindingScope.focusedApp,
    );
  }
}

class _ShortcutListHeader extends StatelessWidget {
  const _ShortcutListHeader();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: theme.textSubtle,
      fontWeight: FontWeight.w700,
    );
    const controlsWidth = 200.0;
    return ColoredBox(
      key: const Key('shortcut-editor-list-header'),
      color: theme.chrome.withValues(alpha: 0.72),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: theme.controls.regular),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: theme.spacing.md),
          child: Row(
            children: [
              SizedBox(width: 18 + theme.spacing.sm),
              Expanded(
                child: Text(
                  context.l10n.shortcutActionColumn,
                  key: const Key('shortcut-editor-action-column'),
                  style: style,
                ),
              ),
              SizedBox(width: theme.spacing.md),
              SizedBox(
                width: controlsWidth,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 132,
                    child: Text(
                      context.l10n.shortcutValueColumn,
                      key: const Key('shortcut-editor-value-column'),
                      textAlign: TextAlign.center,
                      style: style,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutActionRow extends StatelessWidget {
  const _ShortcutActionRow({
    required this.descriptor,
    required this.config,
    required this.customized,
    required this.conflicted,
    required this.onEdit,
    required this.onDisable,
    required this.onRestore,
  });

  final TerminalActionDescriptor descriptor;
  final LocalTerminalKeybindingsConfig config;
  final bool customized;
  final bool conflicted;
  final VoidCallback onEdit;
  final VoidCallback onDisable;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final actionLabel = LocalTerminalShortcutFormatter.actionLabel(
      context.l10n,
      descriptor,
      mobile: context.usesMobileNavigation,
    );
    final binding = LocalTerminalShortcutFormatter.currentBinding(
      descriptor.id,
      config,
    );
    final disabled = binding == null && customized;
    final stateLabel = conflicted
        ? context.l10n.shortcutConflict
        : disabled
        ? context.l10n.shortcutDisabled
        : customized
        ? context.l10n.shortcutCustom
        : binding == null
        ? context.l10n.shortcutUnassigned
        : context.l10n.shortcutDefault;

    if (context.usesMobileNavigation) {
      final identity = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            actionLabel,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (conflicted || customized)
            Text(
              stateLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: conflicted ? theme.danger : theme.textSubtle,
              ),
            ),
        ],
      );
      final controls = Wrap(
        alignment: WrapAlignment.end,
        children: [
          TextButton(
            key: Key('shortcut-edit-${descriptor.id.name}'),
            onPressed: onEdit,
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            child: Text(
              binding == null
                  ? context.l10n.shortcutUnassigned
                  : LocalTerminalShortcutFormatter.bindingLabel(binding),
            ),
          ),
        ],
      );
      return Semantics(
        container: true,
        child: Padding(
          key: Key('shortcut-mobile-row-${descriptor.id.name}'),
          padding: EdgeInsets.symmetric(
            horizontal: theme.spacing.md,
            vertical: theme.spacing.sm,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(14) > 20) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identity,
                    Align(alignment: Alignment.centerRight, child: controls),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: identity),
                  SizedBox(width: theme.spacing.sm),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .5,
                    ),
                    child: controls,
                  ),
                ],
              );
            },
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      label: context.l10n.shortcutActionSemantics(
        actionLabel,
        stateLabel,
        binding == null
            ? context.l10n.noShortcut
            : LocalTerminalShortcutFormatter.bindingLabel(binding),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.md,
          vertical: theme.spacing.sm,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final identity = Row(
              children: [
                Icon(
                  descriptor.icon ?? Icons.bolt_rounded,
                  size: 18,
                  color: conflicted ? theme.danger : theme.textMuted,
                ),
                SizedBox(width: theme.spacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        actionLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: theme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: theme.spacing.xs),
                      Text(
                        <String>[
                          if (binding == null)
                            LocalTerminalShortcutFormatter.categoryLabel(
                              context.l10n,
                              descriptor.category,
                            ),
                          if (conflicted || customized || binding == null)
                            stateLabel,
                          if (binding != null)
                            LocalTerminalShortcutFormatter.scopeLabel(
                              context.l10n,
                              binding.scope,
                            ),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: conflicted ? theme.danger : theme.textSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
            const controlsWidth = 200.0;
            final controls = SizedBox(
              width: controlsWidth,
              child: Row(
                children: [
                  SizedBox(
                    width: 132,
                    child: AppActionButton(
                      buttonKey: Key('shortcut-edit-${descriptor.id.name}'),
                      tone: conflicted
                          ? AppActionTone.danger
                          : AppActionTone.secondary,
                      size: AppActionSize.compact,
                      icon: Icons.keyboard_rounded,
                      label: binding == null
                          ? context.l10n.shortcutUnassigned
                          : LocalTerminalShortcutFormatter.bindingLabel(
                              binding,
                            ),
                      tooltip: context.l10n.editShortcutFor(actionLabel),
                      onPressed: onEdit,
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 30,
                    child: binding == null
                        ? null
                        : AppActionButton(
                            buttonKey: Key(
                              'shortcut-disable-${descriptor.id.name}',
                            ),
                            tone: AppActionTone.ghost,
                            size: AppActionSize.compact,
                            icon: Icons.close_rounded,
                            tooltip: context.l10n.disableShortcutFor(
                              actionLabel,
                            ),
                            onPressed: onDisable,
                          ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 30,
                    child: customized
                        ? AppActionButton(
                            buttonKey: Key(
                              'shortcut-restore-${descriptor.id.name}',
                            ),
                            tone: AppActionTone.ghost,
                            size: AppActionSize.compact,
                            icon: AppIcons.reset,
                            tooltip: context.l10n.restoreShortcutFor(
                              actionLabel,
                            ),
                            onPressed: onRestore,
                          )
                        : null,
                  ),
                ],
              ),
            );
            if (constraints.maxWidth < 500) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  SizedBox(height: theme.spacing.sm),
                  Align(alignment: Alignment.centerRight, child: controls),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: identity),
                SizedBox(width: theme.spacing.md),
                controls,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ShortcutCaptureResult {
  const _ShortcutCaptureResult.binding(this.binding)
    : clear = false,
      restore = false;
  const _ShortcutCaptureResult.clear()
    : binding = null,
      clear = true,
      restore = false;
  const _ShortcutCaptureResult.restore()
    : binding = null,
      clear = false,
      restore = true;

  final LocalTerminalKeyBinding? binding;
  final bool clear;
  final bool restore;
}

class _ShortcutCaptureDialog extends StatefulWidget {
  const _ShortcutCaptureDialog({
    required this.actionLabel,
    required this.initialBinding,
    required this.suggestedScope,
    this.allowRestore = false,
  });

  final String actionLabel;
  final LocalTerminalKeyBinding? initialBinding;
  final TerminalKeyBindingScope suggestedScope;
  final bool allowRestore;

  @override
  State<_ShortcutCaptureDialog> createState() => _ShortcutCaptureDialogState();
}

class _ShortcutCaptureDialogState extends State<_ShortcutCaptureDialog> {
  late TerminalKeyBindingScope _scope;
  LocalTerminalKeyBinding? _candidate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initialScope = widget.initialBinding?.scope ?? widget.suggestedScope;
    _scope = editableTerminalShortcutScopes.contains(initialScope)
        ? initialScope
        : TerminalKeyBindingScope.focusedApp;
    _candidate = widget.initialBinding == null
        ? null
        : _bindingWithScope(widget.initialBinding!, _scope);
  }

  KeyEventResult _handleKeyEvent(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    if (_modifierKeys.contains(key)) {
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    final keyboard = HardwareKeyboard.instance;
    final meta = keyboard.isMetaPressed;
    final control = keyboard.isControlPressed;
    final shift = keyboard.isShiftPressed;
    final alt = keyboard.isAltPressed;
    if ((key == LogicalKeyboardKey.backspace ||
            key == LogicalKeyboardKey.delete) &&
        !meta &&
        !control &&
        !shift &&
        !alt) {
      Navigator.of(context).pop(const _ShortcutCaptureResult.clear());
      return KeyEventResult.handled;
    }
    if (!meta && !control && !alt && !_functionKeys.contains(key)) {
      setState(() {
        _candidate = null;
        _error =
            'Use Command, Control, or Option with the key. Unmodified function keys are also allowed.';
      });
      return KeyEventResult.handled;
    }

    setState(() {
      _candidate = LocalTerminalKeyBinding(
        scope: _scope,
        key: key.debugName ?? key.keyLabel,
        meta: meta,
        control: control,
        shift: shift,
        alt: alt,
      );
      _error = null;
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return AlertDialog(
      key: const Key('shortcut-capture-dialog'),
      title: Text(context.l10n.recordShortcut),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Focus(
            key: const Key('shortcut-capture-focus'),
            autofocus: true,
            onKeyEvent: _handleKeyEvent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.actionLabel,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: theme.spacing.md),
                Semantics(
                  label: context.l10n.activeWhen,
                  container: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.l10n.activeWhen,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: theme.textSubtle,
                        ),
                      ),
                      SizedBox(height: theme.spacing.xs),
                      AppDropdownFormField<TerminalKeyBindingScope>(
                        key: const Key('shortcut-capture-scope'),
                        initialValue: _scope,
                        decoration: const InputDecoration(isDense: true),
                        items: [
                          for (final scope in editableTerminalShortcutScopes)
                            DropdownMenuItem(
                              value: scope,
                              child: Text(
                                LocalTerminalShortcutFormatter.scopeLabel(
                                  context.l10n,
                                  scope,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (scope) {
                          if (scope == null) return;
                          setState(() {
                            _scope = scope;
                            if (_candidate != null) {
                              _candidate = _bindingWithScope(
                                _candidate!,
                                scope,
                              );
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
                SizedBox(height: theme.spacing.lg),
                Semantics(
                  liveRegion: true,
                  label: _candidate == null
                      ? context.l10n.waitingForShortcut
                      : context.l10n.recordedShortcut(
                          LocalTerminalShortcutFormatter.bindingLabel(
                            _candidate!,
                          ),
                        ),
                  child: AppPanel(
                    tone: _error == null
                        ? AppPanelTone.selected
                        : AppPanelTone.danger,
                    padding: EdgeInsets.all(theme.spacing.xl),
                    child: Column(
                      children: [
                        Icon(
                          Icons.keyboard_rounded,
                          color: _error == null ? theme.accent : theme.danger,
                        ),
                        SizedBox(height: theme.spacing.sm),
                        Text(
                          _candidate == null
                              ? context.l10n.pressShortcut
                              : LocalTerminalShortcutFormatter.bindingLabel(
                                  _candidate!,
                                ),
                          key: const Key('shortcut-capture-value'),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: theme.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        SizedBox(height: theme.spacing.xs),
                        Text(
                          _error ?? context.l10n.shortcutCaptureHelp,
                          key: _error == null
                              ? null
                              : const Key('shortcut-capture-error'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _error == null
                                    ? theme.textSubtle
                                    : theme.danger,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        if (widget.allowRestore)
          TextButton(
            key: const Key('shortcut-capture-restore'),
            onPressed: () => Navigator.of(
              context,
            ).pop(const _ShortcutCaptureResult.restore()),
            child: Text(context.l10n.resetToDefault),
          ),
        TextButton(
          key: const Key('shortcut-capture-disable'),
          onPressed: () =>
              Navigator.of(context).pop(const _ShortcutCaptureResult.clear()),
          child: Text(context.l10n.disableShortcut),
        ),
        FilledButton(
          key: const Key('shortcut-capture-apply'),
          onPressed: _candidate == null
              ? null
              : () => Navigator.of(
                  context,
                ).pop(_ShortcutCaptureResult.binding(_candidate)),
          child: Text(context.l10n.apply),
        ),
      ],
    );
  }

  LocalTerminalKeyBinding _bindingWithScope(
    LocalTerminalKeyBinding binding,
    TerminalKeyBindingScope scope,
  ) {
    return LocalTerminalKeyBinding(
      scope: scope,
      key: binding.key,
      meta: binding.meta,
      control: binding.control,
      shift: binding.shift,
      alt: binding.alt,
    );
  }
}

final Set<LogicalKeyboardKey> _modifierKeys = {
  LogicalKeyboardKey.metaLeft,
  LogicalKeyboardKey.metaRight,
  LogicalKeyboardKey.controlLeft,
  LogicalKeyboardKey.controlRight,
  LogicalKeyboardKey.altLeft,
  LogicalKeyboardKey.altRight,
  LogicalKeyboardKey.shiftLeft,
  LogicalKeyboardKey.shiftRight,
};

final Set<LogicalKeyboardKey> _functionKeys = {
  LogicalKeyboardKey.f1,
  LogicalKeyboardKey.f2,
  LogicalKeyboardKey.f3,
  LogicalKeyboardKey.f4,
  LogicalKeyboardKey.f5,
  LogicalKeyboardKey.f6,
  LogicalKeyboardKey.f7,
  LogicalKeyboardKey.f8,
  LogicalKeyboardKey.f9,
  LogicalKeyboardKey.f10,
  LogicalKeyboardKey.f11,
  LogicalKeyboardKey.f12,
  LogicalKeyboardKey.f13,
  LogicalKeyboardKey.f14,
  LogicalKeyboardKey.f15,
  LogicalKeyboardKey.f16,
  LogicalKeyboardKey.f17,
  LogicalKeyboardKey.f18,
  LogicalKeyboardKey.f19,
  LogicalKeyboardKey.f20,
  LogicalKeyboardKey.f21,
  LogicalKeyboardKey.f22,
  LogicalKeyboardKey.f23,
  LogicalKeyboardKey.f24,
};
