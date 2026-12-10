import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/configuration/data_api_configuration.dart';
import '../../data/configuration/data_api_configuration_repository.dart';
import '../../data/configuration/oauth_sign_in_panel.dart';
import '../../data/services/portable_master_key.dart';
import '../../data/sync/api_sync_panel.dart';
import '../../ui/app_ui.dart';
import '../ai/ai_settings.dart';
import '../ai/ai_settings_dialog.dart';
import '../config/local_terminal_config_models.dart';
import '../config/local_terminal_keybinding_resolver.dart';
import '../config/shortcut_editor.dart';
import '../preferences/app_preferences_models.dart';
import '../profiles/profile_models.dart';
import '../security/master_key_management.dart';
import '../terminal/terminal_viewport_colors.dart';

class DefaultsAndAppearanceSelection {
  const DefaultsAndAppearanceSelection({
    required this.configuredDefaultProfileId,
    required this.themeMode,
    this.preferredTerminalMode,
    required this.languageMode,
    required this.terminalViewportPadding,
    required this.restoreLayout,
    this.sshWrapper = true,
    this.sshAutoInject = true,
    required this.osc52Policy,
    required this.openUrlPolicy,
    required this.requestAttentionPolicy,
    required this.reportVariableDecisions,
    required this.keybindings,
    this.dataApiConfiguration = const DataApiConfiguration.disabled(),
    this.dataApiRemoteLogin,
    this.migrateLocalDataToRemote = false,
    this.migrateRemoteDataToLocal = false,
    this.updatedProfile,
    this.openProfiles = false,
  });

  final String? configuredDefaultProfileId;
  final TerminalThemeMode themeMode;
  final TerminalViewMode? preferredTerminalMode;
  final TerminalLanguageMode languageMode;
  final double terminalViewportPadding;
  final bool restoreLayout;
  final bool sshWrapper;
  final bool sshAutoInject;
  final LocalTerminalOsc52Policy osc52Policy;
  final LocalTerminalOpenUrlPolicy openUrlPolicy;
  final LocalTerminalRequestAttentionPolicy requestAttentionPolicy;
  final Map<String, LocalTerminalReportVariablePolicy> reportVariableDecisions;
  final LocalTerminalKeybindingsConfig keybindings;
  final DataApiConfiguration dataApiConfiguration;
  final DataApiRemoteLoginRequest? dataApiRemoteLogin;
  final bool migrateLocalDataToRemote;
  final bool migrateRemoteDataToLocal;
  final TerminalProfile? updatedProfile;
  final bool openProfiles;
}

enum _DefaultsSection { general, appearance, shortcuts, security, data, ai }

enum _TerminalModePreference {
  platform(null),
  normal(TerminalViewMode.normal),
  blocks(TerminalViewMode.blocks);

  const _TerminalModePreference(this.mode);
  final TerminalViewMode? mode;
}

enum _TerminalPermissionKind { osc52, openUrl, requestAttention }

enum _PermissionRisk { low, medium, high }

List<Widget> _visibleDefaultsSectionChildren({
  required bool showAll,
  required _DefaultsSection selectedSection,
  required List<Widget> children,
}) {
  final visibleChildren = <Widget>[];
  var currentSection = _DefaultsSection.general;
  for (final child in children) {
    if (child is _DefaultsSectionMarker) {
      currentSection = child.section;
    } else if (showAll || currentSection == selectedSection) {
      visibleChildren.add(child);
    }
  }
  return visibleChildren;
}

class _DefaultsSectionMarker extends StatelessWidget {
  const _DefaultsSectionMarker(this.section);

  final _DefaultsSection section;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _DefaultsSectionColumn extends StatelessWidget {
  const _DefaultsSectionColumn({
    required this.showAll,
    required this.selectedSection,
    required this.children,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final bool showAll;
  final _DefaultsSection selectedSection;
  final List<Widget> children;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      children: _visibleDefaultsSectionChildren(
        showAll: showAll,
        selectedSection: selectedSection,
        children: children,
      ),
    );
  }
}

class DefaultsAndAppearanceDialog extends StatefulWidget {
  const DefaultsAndAppearanceDialog({
    super.key,
    required this.profiles,
    required this.configuredDefaultProfileId,
    required this.effectiveDefaultProfileId,
    required this.themeMode,
    this.preferredTerminalMode,
    this.languageMode = TerminalLanguageMode.system,
    required this.terminalViewportPadding,
    required this.restoreLayout,
    this.sshWrapper = true,
    this.sshAutoInject = true,
    required this.osc52Policy,
    required this.openUrlPolicy,
    required this.requestAttentionPolicy,
    required this.reportVariableDecisions,
    this.keybindings = const LocalTerminalKeybindingsConfig(),
    this.dataApiConfiguration = const DataApiConfiguration.disabled(),
    this.activeDataApiDeployment,
    this.dataApiConfigurationRecoveryRequired = false,
    this.localDataApiAvailable = false,
    this.localSessionsEnabled = true,
    this.masterKeyRepository,
    this.openDataServiceInitially = false,
    this.aiSettings,
    this.fullPage = false,
    this.accountManager,
    this.onAccountChanged,
  });

  final bool fullPage;
  final List<TerminalProfile> profiles;
  final String? configuredDefaultProfileId;
  final String? effectiveDefaultProfileId;
  final TerminalThemeMode themeMode;
  final TerminalViewMode? preferredTerminalMode;
  final TerminalLanguageMode languageMode;
  final double terminalViewportPadding;
  final bool restoreLayout;
  final bool sshWrapper;
  final bool sshAutoInject;
  final LocalTerminalOsc52Policy osc52Policy;
  final LocalTerminalOpenUrlPolicy openUrlPolicy;
  final LocalTerminalRequestAttentionPolicy requestAttentionPolicy;
  final Map<String, LocalTerminalReportVariablePolicy> reportVariableDecisions;
  final LocalTerminalKeybindingsConfig keybindings;
  final DataApiConfiguration dataApiConfiguration;
  final DataApiDeployment? activeDataApiDeployment;
  final bool dataApiConfigurationRecoveryRequired;
  final bool localDataApiAvailable;
  final bool localSessionsEnabled;
  final PortableMasterKeyRepository? masterKeyRepository;
  final bool openDataServiceInitially;
  final AiSettingsController? aiSettings;
  final DataApiAccountManager? accountManager;
  final Future<void> Function()? onAccountChanged;

  @override
  State<DefaultsAndAppearanceDialog> createState() =>
      _DefaultsAndAppearanceDialogState();
}

class _DefaultsAndAppearanceDialogState
    extends State<DefaultsAndAppearanceDialog> {
  final ScrollController _scrollController = ScrollController();
  late final TextEditingController _remoteDataApiUrlController;
  late final TextEditingController _remoteDataApiUsernameController;
  late final TextEditingController _remoteDataApiPasswordController;
  late String? _selectedProfileId;
  late String? _selectedTerminalPresetId;
  late TerminalThemeMode _selectedThemeMode;
  late TerminalViewMode? _selectedTerminalMode;
  late TerminalLanguageMode _selectedLanguageMode;
  late double _selectedTerminalViewportPadding;
  late bool _selectedRestoreLayout;
  late bool _selectedSshWrapper;
  late bool _selectedSshAutoInject;
  late LocalTerminalOsc52Policy _selectedOsc52Policy;
  late LocalTerminalOpenUrlPolicy _selectedOpenUrlPolicy;
  late LocalTerminalRequestAttentionPolicy _selectedRequestAttentionPolicy;
  late Map<String, LocalTerminalReportVariablePolicy>
  _selectedReportVariableDecisions;
  late LocalTerminalKeybindingsConfig _selectedKeybindings;
  late DataApiDeployment _selectedDataApiDeployment;
  late DataApiConfiguration _savedDataApiConfiguration;
  DataApiAccountInfo? _account;
  bool _accountBusy = false;
  String? _accountError;
  bool _accountLoadFailed = false;
  Key _accountErrorKey = const Key('data-api-account-error');
  bool _remoteReconnectRequested = false;
  bool _customSyncService = false;
  String _remoteAuthMethod = _defaultRemoteAuthMethod;
  static String get _defaultRemoteAuthMethod =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS)
      ? 'apple'
      : 'password';
  bool _remoteDataApiUrlEdited = false;
  bool _showShortcutEditor = false;
  bool _showReportVariableManagement = false;
  String _terminalPresetFilter = '';
  late _DefaultsSection _selectedSection;
  late bool _mobileSectionOpen;
  _TerminalPermissionKind _selectedPermissionDetail =
      _TerminalPermissionKind.openUrl;

  @override
  void initState() {
    super.initState();
    widget.aiSettings?.addListener(_handleRemoteDataApiFieldChanged);
    final configuredProfileId = widget.configuredDefaultProfileId;
    _selectedProfileId =
        configuredProfileId != null &&
            widget.profiles.any((profile) => profile.id == configuredProfileId)
        ? configuredProfileId
        : null;
    _mobileSectionOpen = widget.openDataServiceInitially;
    _selectedSection = widget.openDataServiceInitially
        ? _DefaultsSection.data
        : _DefaultsSection.general;
    _selectedThemeMode = widget.themeMode;
    _selectedTerminalMode = widget.preferredTerminalMode;
    _selectedLanguageMode = widget.languageMode;
    _selectedTerminalViewportPadding = widget.terminalViewportPadding;
    _selectedRestoreLayout = widget.restoreLayout;
    _selectedSshWrapper = widget.sshWrapper;
    _selectedSshAutoInject = widget.sshAutoInject;
    _selectedOsc52Policy = widget.osc52Policy;
    _selectedOpenUrlPolicy = widget.openUrlPolicy;
    _selectedRequestAttentionPolicy = widget.requestAttentionPolicy;
    _selectedReportVariableDecisions = Map.unmodifiable(
      widget.reportVariableDecisions,
    );
    _selectedKeybindings = widget.keybindings;
    _savedDataApiConfiguration = widget.dataApiConfiguration;
    _selectedDataApiDeployment = _savedDataApiConfiguration.deployment;
    _remoteDataApiUrlController = TextEditingController(
      text:
          _savedDataApiConfiguration.remoteBaseUri?.toString() ??
          defaultRemoteDataApiBaseUrl,
    );
    _customSyncService =
        Uri.tryParse(_remoteDataApiUrlController.text)?.origin !=
        Uri.parse(defaultRemoteDataApiBaseUrl).origin;
    if (_customSyncService) _remoteAuthMethod = 'password';
    _remoteDataApiUsernameController = TextEditingController();
    _remoteDataApiPasswordController = TextEditingController();
    for (final controller in <TextEditingController>[
      _remoteDataApiUrlController,
      _remoteDataApiUsernameController,
      _remoteDataApiPasswordController,
    ]) {
      controller.addListener(_handleRemoteDataApiFieldChanged);
    }
    if (widget.accountManager != null) {
      _accountBusy = true;
      unawaited(_refreshAccount());
    }
    _selectedTerminalPresetId = _matchingPresetIdFor(
      _effectiveProfileFor(
        configuredProfileId: _selectedProfileId,
        effectiveProfileId: widget.effectiveDefaultProfileId,
      ),
    );
  }

  Future<void> _refreshAccount() async {
    final manager = widget.accountManager;
    if (manager == null) return;
    try {
      final configuration = await manager.loadForSettings();
      final account = await manager.loadAccountInfo();
      if (!mounted) return;
      setState(() {
        _accountLoadFailed = false;
        _account = account;
        _savedDataApiConfiguration = configuration;
        if (account != null) {
          _selectedDataApiDeployment = DataApiDeployment.remote;
        }
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _accountLoadFailed = true;
          _accountError = displayDataServiceMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  Future<void> _authenticateOAuth(DataApiRemoteLoginRequest request) async {
    final manager = widget.accountManager;
    if (manager == null) throw StateError('Account settings are unavailable.');
    try {
      await manager.connectAndSaveRemote(request);
    } on DataApiRemoteRevocationPendingWarning {
      /* New session is committed. */
    } on DataApiSecureSessionMutationException catch (warning) {
      if (!warning.configurationSaved) rethrow;
    }
    // Persistence already committed: a view refresh must not revoke the login.
    try {
      await widget.onAccountChanged?.call();
    } on Object catch (error) {
      if (mounted) {
        setState(() => _accountError = displayDataServiceMessage(error));
      }
    }
    if (mounted) await _refreshAccount();
  }

  Future<void> _authenticate({bool signOut = false}) async {
    final manager = widget.accountManager;
    if (manager == null || _accountBusy) return;
    final request = signOut ? null : _remoteLoginRequest;
    if (!signOut && (_account != null || request == null)) return;
    setState(() {
      _accountBusy = true;
      _accountError = null;
      _accountErrorKey = const Key('data-api-account-error');
    });
    var committed = false;
    try {
      try {
        if (signOut) {
          await manager.signOut();
        } else {
          await manager.connectAndSaveRemote(request!);
        }
        committed = true;
      } on DataApiRemoteRevocationPendingWarning {
        committed = true;
        if (mounted) {
          _accountErrorKey = const Key('data-api-revocation-pending-warning');
          _accountError = signOut
              ? context.l10n.dataServiceSyncDisabledCleanupPending
              : context.l10n.dataServiceConfigurationSavedCleanupPending;
        }
      } on DataApiSecureSessionMutationException catch (warning) {
        committed = warning.configurationSaved;
        if (!committed) rethrow;
        if (mounted) {
          _accountErrorKey = const Key('data-api-secure-session-warning');
          _accountError = warning.toString();
        }
      }
      await widget.onAccountChanged?.call();
    } on DataApiAppleLoginCanceled {
      // Consent cancellation leaves the form available for another attempt.
    } on Object catch (error) {
      if (mounted) {
        setState(() => _accountError = displayDataServiceMessage(error));
      }
    } finally {
      if (mounted && committed) {
        _remoteDataApiPasswordController.clear();
        _remoteDataApiUsernameController.clear();
        _remoteReconnectRequested = false;
        _remoteAuthMethod = _defaultRemoteAuthMethod;
        await _refreshAccount();
      }
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  @override
  void dispose() {
    widget.aiSettings?.removeListener(_handleRemoteDataApiFieldChanged);
    for (final controller in <TextEditingController>[
      _remoteDataApiUrlController,
      _remoteDataApiUsernameController,
      _remoteDataApiPasswordController,
    ]) {
      controller
        ..removeListener(_handleRemoteDataApiFieldChanged)
        ..dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  void _handleRemoteDataApiFieldChanged() {
    setState(() {});
  }

  DataApiConfiguration? get _selectedDataApiConfiguration {
    return switch (_selectedDataApiDeployment) {
      DataApiDeployment.disabled => const DataApiConfiguration.disabled(),
      DataApiDeployment.local =>
        widget.localDataApiAvailable
            ? const DataApiConfiguration.local()
            : null,
      DataApiDeployment.remote =>
        _remoteDataApiUrlController.text.trim().isEmpty
            ? null
            : _tryRemoteDataApiConfiguration(_remoteDataApiUrlController.text),
    };
  }

  DataApiConfiguration? _tryRemoteDataApiConfiguration(String value) {
    try {
      return DataApiConfiguration.remote(value);
    } on FormatException {
      return null;
    }
  }

  String? get _remoteDataApiUrlError {
    if (!_remoteDataApiUrlEdited) {
      return null;
    }
    final value = _remoteDataApiUrlController.text.trim();
    if (value.isEmpty) {
      return context.l10n.enterRemoteApiBaseUrl;
    }
    try {
      DataApiConfiguration.remote(value);
      return null;
    } on FormatException catch (error) {
      return error.message.contains('requires HTTPS')
          ? context.l10n.remoteApiRequiresHttps
          : context.l10n.remoteApiBaseUrlWithoutCredentials;
    }
  }

  bool get _requiresRemoteLogin {
    final selected = _selectedDataApiConfiguration;
    return !_accountLoadFailed &&
        _account == null &&
        selected?.deployment == DataApiDeployment.remote &&
        (selected != _savedDataApiConfiguration ||
            _remoteReconnectRequested ||
            widget.accountManager != null);
  }

  DataApiDeployment get _sourceDataApiDeployment =>
      widget.activeDataApiDeployment ?? _savedDataApiConfiguration.deployment;

  DataApiRemoteLoginRequest? get _remoteLoginRequest {
    final configuration = _selectedDataApiConfiguration;
    final baseUri = configuration?.remoteBaseUri;
    if (!_requiresRemoteLogin || baseUri == null) {
      return null;
    }
    try {
      if (_remoteAuthMethod != 'password') {
        return DataApiRemoteLoginRequest.apple(
          baseUri: baseUri,
          username: _remoteAuthMethod == 'link'
              ? _remoteDataApiUsernameController.text
              : null,
          password: _remoteAuthMethod == 'link'
              ? _remoteDataApiPasswordController.text
              : null,
        );
      }
      return DataApiRemoteLoginRequest(
        baseUri: baseUri,
        username: _remoteDataApiUsernameController.text,
        password: _remoteDataApiPasswordController.text,
      );
    } on FormatException {
      return null;
    }
  }

  InputDecoration _dataServiceInputDecoration(
    BuildContext context, {
    String? hintText,
    String? errorText,
  }) {
    final theme = context.appTheme;
    final textTheme = Theme.of(context).textTheme;
    return InputDecoration(
      isDense: true,
      hintText: hintText,
      errorText: errorText,
      errorMaxLines: 2,
      constraints: BoxConstraints(minHeight: theme.controls.regular),
      contentPadding: EdgeInsets.symmetric(
        horizontal: theme.spacing.md,
        vertical: theme.spacing.sm,
      ),
      labelStyle: textTheme.labelMedium?.copyWith(color: theme.textMuted),
      floatingLabelStyle: textTheme.labelMedium?.copyWith(
        color: theme.focusRing,
        fontWeight: FontWeight.w600,
      ),
      helperStyle: textTheme.bodySmall?.copyWith(color: theme.textSubtle),
    );
  }

  TerminalProfile? _effectiveProfileFor({
    required String? configuredProfileId,
    required String? effectiveProfileId,
  }) {
    for (final profile in widget.profiles) {
      if (profile.id == configuredProfileId) {
        return profile;
      }
    }
    for (final profile in widget.profiles) {
      if (profile.id == effectiveProfileId) {
        return profile;
      }
    }
    if (widget.profiles.isEmpty) {
      return null;
    }
    return widget.profiles.first;
  }

  String? _matchingPresetIdFor(TerminalProfile? profile) {
    if (profile == null) {
      return null;
    }
    for (final preset in terminalThemePresets) {
      if (preset.matchesColors(profile.appearance.colors)) {
        return preset.id;
      }
    }
    return null;
  }

  TerminalThemePreset? get _selectedPreset {
    final selectedPresetId = _selectedTerminalPresetId;
    if (selectedPresetId == null) {
      return null;
    }
    for (final preset in terminalThemePresets) {
      if (preset.id == selectedPresetId) {
        return preset;
      }
    }
    return null;
  }

  TerminalProfile? _updatedProfileForPreset(TerminalProfile? effectiveProfile) {
    final preset = _selectedPreset;
    if (preset == null || effectiveProfile == null) {
      return null;
    }
    if (preset.matchesColors(effectiveProfile.appearance.colors)) {
      return null;
    }
    return effectiveProfile.copyWith(
      appearance: effectiveProfile.appearance.copyWith(colors: preset.palette),
    );
  }

  bool _terminalPresetMatchesFilter(TerminalThemePreset preset, String filter) {
    if (filter.isEmpty) {
      return true;
    }
    return '${preset.name} ${preset.tone.label}'.toLowerCase().contains(filter);
  }

  void _setShortcutEditorVisible(bool visible) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _showShortcutEditor = visible;
    });
  }

  void _selectSection(_DefaultsSection section) {
    if (_selectedSection == section) {
      if (!_mobileSectionOpen) setState(() => _mobileSectionOpen = true);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedSection = section;
      _mobileSectionOpen = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  bool _hasChanges(TerminalProfile? effectiveProfile) {
    final selectedDataApiConfiguration = _selectedDataApiConfiguration;
    return _requiresRemoteLogin ||
        widget.dataApiConfigurationRecoveryRequired ||
        _selectedProfileId != widget.configuredDefaultProfileId ||
        _selectedThemeMode != widget.themeMode ||
        _selectedTerminalMode != widget.preferredTerminalMode ||
        _selectedLanguageMode != widget.languageMode ||
        _selectedTerminalViewportPadding != widget.terminalViewportPadding ||
        _selectedRestoreLayout != widget.restoreLayout ||
        _selectedSshWrapper != widget.sshWrapper ||
        _selectedSshAutoInject != widget.sshAutoInject ||
        _selectedOsc52Policy != widget.osc52Policy ||
        _selectedOpenUrlPolicy != widget.openUrlPolicy ||
        _selectedRequestAttentionPolicy != widget.requestAttentionPolicy ||
        !mapEquals(
          _selectedReportVariableDecisions,
          widget.reportVariableDecisions,
        ) ||
        _selectedKeybindings != widget.keybindings ||
        (selectedDataApiConfiguration != null &&
            selectedDataApiConfiguration != _savedDataApiConfiguration) ||
        _remoteReconnectRequested ||
        _updatedProfileForPreset(effectiveProfile) != null;
  }

  @override
  Widget build(BuildContext context) {
    return _buildThemedDialog(context);
  }

  Widget _buildGeneralSettings(
    BuildContext context, {
    required bool desktopPresentation,
    required TerminalProfile? effectiveProfile,
    required DataApiConfiguration? selectedDataApiConfiguration,
  }) {
    final theme = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desktopPresentation) ...[
          _DefaultsSectionIntro(
            title: context.l10n.general,
            description: context.l10n.generalSettingsDescription,
          ),
          SizedBox(height: theme.spacing.xl),
        ],
        _DefaultsSettingsGroup(
          groupKey: const Key('defaults-new-session-group'),
          decorated: desktopPresentation,
          title: context.l10n.configurationNewSessions,
          child: _MobileSettingsDisclosure(
            title: !context.usesMobileNavigation
                ? context.l10n.defaultProfile
                : context.l10n.mobileDefaultConnection,
            children: [
              AppConfigurationField(
                labelWidth: 112,
                breakpoint: desktopPresentation ? 420 : 520,
                label: context.l10n.defaultProfile,
                showLabel: false,
                helper: effectiveProfile == null
                    ? (!context.usesMobileNavigation
                          ? context.l10n.noProfileForNewTabs
                          : context.l10n.mobileNoDefaultConnection)
                    : _selectedProfileId == null
                    ? context.usesMobileNavigation
                          ? context.l10n.mobileAutomaticConnection(
                              effectiveProfile.name,
                            )
                          : context.l10n.newTabsUseProfileAutomatically(
                              effectiveProfile.name,
                            )
                    : _defaultProfileSubtitle(effectiveProfile),
                child: AppDropdownFormField<String>(
                  key: const Key('defaults-profile-select'),
                  initialValue: _selectedProfileId,
                  hint: Text(context.l10n.useAutomaticFallback),
                  isExpanded: true,
                  itemHeight: null,
                  decoration: const InputDecoration(),
                  selectedItemBuilder: (context) => [
                    Text(context.l10n.useAutomaticFallback),
                    for (final profile in widget.profiles)
                      Text(profile.name, overflow: TextOverflow.ellipsis),
                  ],
                  items: [
                    DropdownMenuItem<String>(
                      key: const Key('default-profile-option-fallback'),
                      value: null,
                      child: Text(context.l10n.useAutomaticFallback),
                    ),
                    for (final profile in widget.profiles)
                      DropdownMenuItem<String>(
                        key: Key('default-profile-option-${profile.id}'),
                        value: profile.id,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                _defaultProfileSubtitle(profile),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: theme.textSubtle),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedProfileId = value;
                      _selectedTerminalPresetId = _matchingPresetIdFor(
                        _effectiveProfileFor(
                          configuredProfileId: value,
                          effectiveProfileId: widget.effectiveDefaultProfileId,
                        ),
                      );
                    });
                  },
                ),
              ),
              if (!context.usesMobileNavigation)
                SizedBox(height: theme.spacing.md),
              if (!context.usesMobileNavigation)
                _ProfilesNotice(
                  effectiveProfile: effectiveProfile,
                  onOpenProfiles: effectiveProfile == null
                      ? null
                      : () {
                          Navigator.of(context).pop(
                            DefaultsAndAppearanceSelection(
                              configuredDefaultProfileId: _selectedProfileId,
                              themeMode: _selectedThemeMode,
                              preferredTerminalMode: _selectedTerminalMode,
                              languageMode: _selectedLanguageMode,
                              terminalViewportPadding:
                                  _selectedTerminalViewportPadding,
                              restoreLayout: _selectedRestoreLayout,
                              sshWrapper: _selectedSshWrapper,
                              sshAutoInject: _selectedSshAutoInject,
                              osc52Policy: _selectedOsc52Policy,
                              openUrlPolicy: _selectedOpenUrlPolicy,
                              requestAttentionPolicy:
                                  _selectedRequestAttentionPolicy,
                              reportVariableDecisions:
                                  _selectedReportVariableDecisions,
                              keybindings: _selectedKeybindings,
                              dataApiConfiguration:
                                  selectedDataApiConfiguration ??
                                  _savedDataApiConfiguration,
                              dataApiRemoteLogin: null,
                              updatedProfile: null,
                              openProfiles: true,
                            ),
                          );
                        },
                ),
            ],
          ),
        ),
        SizedBox(height: theme.spacing.lg),
        _DefaultsSettingsGroup(
          groupKey: const Key('defaults-language-group'),
          decorated: desktopPresentation,
          title: context.l10n.configurationLanguage,
          child: AppConfigurationField(
            showLabel: false,
            labelWidth: 112,
            breakpoint: desktopPresentation ? 420 : 520,
            label: context.l10n.configurationLanguage,
            helper: context.l10n.languageModeDescription(
              _selectedLanguageMode.name,
            ),
            child: AppDropdownFormField<TerminalLanguageMode>(
              key: const Key('defaults-language-options'),
              initialValue: _selectedLanguageMode,
              isExpanded: true,
              items: [
                for (final mode in TerminalLanguageMode.values)
                  DropdownMenuItem<TerminalLanguageMode>(
                    key: Key('default-language-option-${mode.name}'),
                    value: mode,
                    child: Text(context.l10n.languageModeName(mode.name)),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedLanguageMode = value);
                }
              },
            ),
          ),
        ),
        SizedBox(height: theme.spacing.lg),
        _DefaultsSettingsGroup(
          groupKey: const Key('defaults-terminal-mode-group'),
          decorated: desktopPresentation,
          title: context.l10n.preferredTerminalMode,
          child: AppConfigurationField(
            labelWidth: 112,
            breakpoint: desktopPresentation ? 420 : 520,
            showLabel: false,
            label: context.l10n.preferredTerminalMode,
            helper: context.l10n.preferredTerminalModeHelp,
            child: AppDropdownFormField<_TerminalModePreference>(
              key: const Key('defaults-terminal-mode-options'),
              initialValue: _TerminalModePreference.values.firstWhere(
                (value) => value.mode == _selectedTerminalMode,
              ),
              isExpanded: true,
              items: [
                for (final mode in _TerminalModePreference.values)
                  DropdownMenuItem(
                    key: Key('default-terminal-mode-${mode.name}'),
                    enabled:
                        mode != _TerminalModePreference.blocks ||
                        (Theme.of(context).platform != TargetPlatform.iOS &&
                            Theme.of(context).platform !=
                                TargetPlatform.android) ||
                        widget.aiSettings?.hasLlmConfiguration == true,
                    value: mode,
                    child: Text(switch (mode) {
                      _TerminalModePreference.platform =>
                        context.l10n.terminalModePlatformDefault,
                      _TerminalModePreference.normal =>
                        context.l10n.terminalModeNormal,
                      _TerminalModePreference.blocks =>
                        (Theme.of(context).platform == TargetPlatform.iOS ||
                                Theme.of(context).platform ==
                                    TargetPlatform.android)
                            ? 'Block + AI'
                            : context.l10n.terminalModeBlocks,
                    }),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedTerminalMode = value.mode);
                }
              },
            ),
          ),
        ),
        SizedBox(height: theme.spacing.lg),
      ],
    );
  }

  Widget _buildAiEntry(BuildContext context) => ListenableBuilder(
    listenable: widget.aiSettings!,
    builder: (context, _) => Material(
      type: MaterialType.transparency,
      child: ListTile(
        key: const Key('defaults-ai-settings'),
        horizontalTitleGap: 12,
        contentPadding: EdgeInsets.symmetric(
          horizontal: context.usesMobileNavigation
              ? 16
              : context.appTheme.spacing.sm,
        ),
        leading: const SizedBox(width: 28, child: Icon(AppIcons.aiWorkspace)),
        title: const Text('AI'),
        trailing: const Icon(Icons.chevron_right),
        selected: _selectedSection == _DefaultsSection.ai,
        onTap: () => _selectSection(_DefaultsSection.ai),
      ),
    ),
  );

  Widget _buildThemedDialog(BuildContext context) {
    final theme = context.appTheme;
    final dataServiceFieldTextStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: theme.textPrimary);
    final mediaSize = MediaQuery.sizeOf(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardVisible = keyboardInset > 0;
    final compactLayout =
        mediaSize.width < 600 ||
        (context.usesTouchControlDensity && mediaSize.shortestSide < 600);
    final compactKeyboardLayout =
        keyboardVisible &&
        (compactLayout || mediaSize.height < mediaSize.width);
    final desktopPlatform = switch (Theme.of(context).platform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => false,
    };
    final edgeToEdge = compactLayout || widget.fullPage;
    final dialogInset = edgeToEdge ? 0.0 : theme.spacing.xxl;
    final dialogWidth = edgeToEdge
        ? mediaSize.width
        : (mediaSize.width - dialogInset * 2).clamp(0.0, 880.0);
    final dialogHeight = edgeToEdge
        ? mediaSize.height - keyboardInset
        : (mediaSize.height - keyboardInset - dialogInset * 2).clamp(
            0.0,
            640.0,
          );
    final showSectionNavigation =
        desktopPlatform &&
        !compactLayout &&
        !keyboardVisible &&
        dialogWidth >= 600 &&
        dialogHeight >= 320;
    final mobileNavigation = !desktopPlatform;
    final showSectionContent = showSectionNavigation || mobileNavigation;
    final showMobileSections = mobileNavigation && !_mobileSectionOpen;
    final showStandaloneShortcutEditor =
        (_showShortcutEditor ||
            (mobileNavigation &&
                _mobileSectionOpen &&
                _selectedSection == _DefaultsSection.shortcuts)) &&
        !showSectionNavigation;
    final effectiveProfile = _effectiveProfileFor(
      configuredProfileId: _selectedProfileId,
      effectiveProfileId: widget.effectiveDefaultProfileId,
    );
    final hasChanges = _hasChanges(effectiveProfile);
    final selectedDataApiConfiguration = _selectedDataApiConfiguration;
    final remoteLoginRequest = _remoteLoginRequest;
    final selectedPreset = _selectedPreset;
    final terminalPresetFilter = _terminalPresetFilter.trim().toLowerCase();
    final showCurrentPreset =
        terminalPresetFilter.isEmpty ||
        'keep current custom colors'.contains(terminalPresetFilter);
    final visibleTerminalPresets = terminalThemePresets
        .where(
          (preset) =>
              _terminalPresetMatchesFilter(preset, terminalPresetFilter),
        )
        .toList(growable: false);
    final allowedReportVariables = _selectedReportVariableDecisions.values
        .where((policy) => policy == LocalTerminalReportVariablePolicy.allow)
        .length;
    final deniedReportVariables =
        _selectedReportVariableDecisions.length - allowedReportVariables;
    final reportVariableDecisionEntries =
        _selectedReportVariableDecisions.entries.toList(growable: false)
          ..sort((left, right) => left.key.compareTo(right.key));
    final shortcutHasCustomizations =
        _selectedKeybindings.disabledDefaultActions.isNotEmpty ||
        _selectedKeybindings.overrides.isNotEmpty;

    final canConfirmSettings =
        !_accountBusy &&
        LocalTerminalKeyBindingResolver.conflicts(
          LocalTerminalKeyBindingResolver.resolve(config: _selectedKeybindings),
        ).isEmpty &&
        selectedDataApiConfiguration != null &&
        (!_requiresRemoteLogin || remoteLoginRequest != null);
    Future<void> confirmSettings() async {
      if (!canConfirmSettings) return;
      if (_requiresRemoteLogin && widget.accountManager != null) {
        await _authenticate();
        return;
      }
      Navigator.of(context).pop(
        DefaultsAndAppearanceSelection(
          configuredDefaultProfileId: _selectedProfileId,
          themeMode: _selectedThemeMode,
          preferredTerminalMode: _selectedTerminalMode,
          languageMode: _selectedLanguageMode,
          terminalViewportPadding: _selectedTerminalViewportPadding,
          restoreLayout: _selectedRestoreLayout,
          sshWrapper: _selectedSshWrapper,
          sshAutoInject: _selectedSshAutoInject,
          osc52Policy: _selectedOsc52Policy,
          openUrlPolicy: _selectedOpenUrlPolicy,
          requestAttentionPolicy: _selectedRequestAttentionPolicy,
          reportVariableDecisions: _selectedReportVariableDecisions,
          keybindings: _selectedKeybindings,
          dataApiConfiguration: selectedDataApiConfiguration,
          dataApiRemoteLogin: remoteLoginRequest,
          updatedProfile: _updatedProfileForPreset(effectiveProfile),
          openProfiles: false,
        ),
      );
    }

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler:
            mobileNavigation && MediaQuery.sizeOf(context).shortestSide < 600
            ? TextScaler.noScaling
            : MediaQuery.textScalerOf(context),
      ),
      child: Semantics(
        identifier: 'defaults-dialog',
        container: true,
        explicitChildNodes: true,
        child: AppDialogScaffold(
          key: const Key('defaults-dialog'),
          title: showStandaloneShortcutEditor
              ? (mobileNavigation
                    ? context.l10n.mobileExternalKeyboard
                    : context.l10n.keyboardShortcuts)
              : mobileNavigation && _mobileSectionOpen
              ? _defaultsSectionTitle(context, _selectedSection)
              : mobileNavigation
              ? context.l10n.mobileSettings
              : context.l10n.defaultsAppearance,
          subtitle: compactLayout || compactKeyboardLayout
              ? null
              : showStandaloneShortcutEditor
              ? context.l10n.keyboardShortcutsDescription
              : null,
          leading: showStandaloneShortcutEditor
              ? AppActionButton(
                  buttonKey: const Key('defaults-shortcuts-back'),
                  tooltip: context.l10n.backToDefaultsAppearance,
                  tone: AppActionTone.ghost,
                  size: AppActionSize.dense,
                  icon: context.usesAppleGroups
                      ? Icons.chevron_left_rounded
                      : AppIcons.back,
                  onPressed: () {
                    _setShortcutEditorVisible(false);
                    if (context.usesMobileNavigation) {
                      setState(() => _mobileSectionOpen = false);
                    }
                  },
                )
              : mobileNavigation || compactLayout
              ? AppActionButton(
                  buttonKey: const Key('defaults-mobile-back'),
                  tooltip: mobileNavigation && _mobileSectionOpen
                      ? context.l10n.backToDefaultsAppearance
                      : context.l10n.closeDefaults,
                  tone: AppActionTone.ghost,
                  size: AppActionSize.dense,
                  icon: mobileNavigation && !_mobileSectionOpen
                      ? Icons.close_rounded
                      : context.usesAppleGroups
                      ? Icons.chevron_left_rounded
                      : AppIcons.back,
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    if (context.usesMobileNavigation && _mobileSectionOpen) {
                      setState(() => _mobileSectionOpen = false);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
                )
              : null,
          actions: showStandaloneShortcutEditor && compactLayout
              ? [
                  PopupMenuButton<bool>(
                    popUpAnimationStyle: appDialogAnimation(context),
                    key: const Key('shortcut-editor-mobile-menu'),
                    tooltip: context.l10n.moreShortcutActions,
                    icon: Icon(
                      Icons.more_horiz_outlined,
                      semanticLabel: context.l10n.moreShortcutActions,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedKeybindings =
                            const LocalTerminalKeybindingsConfig();
                      });
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<bool>(
                        key: const Key('shortcut-editor-restore-all'),
                        value: true,
                        enabled: shortcutHasCustomizations,
                        child: Row(
                          children: [
                            const Icon(Icons.restart_alt_rounded, size: 20),
                            SizedBox(width: theme.spacing.sm),
                            Text(context.l10n.restoreAllDefaults),
                          ],
                        ),
                      ),
                    ],
                  ),
                ]
              : const [],
          onClose: mobileNavigation || compactLayout
              ? null
              : () => Navigator.of(context).pop(),
          closeTooltip: context.l10n.closeDefaults,
          insetPadding: EdgeInsets.all(dialogInset),
          constraints: edgeToEdge
              ? const BoxConstraints()
              : const BoxConstraints(maxWidth: 880),
          width: dialogWidth,
          height: dialogHeight,
          expandBody: true,
          centerInViewport: !edgeToEdge,
          borderRadius: edgeToEdge ? BorderRadius.zero : null,
          titleTextStyle: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: theme.textPrimary),
          subtitleTextStyle: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: theme.textSubtle),
          headerPadding: mobileNavigation
              ? const EdgeInsets.symmetric(horizontal: 4)
              : EdgeInsets.fromLTRB(
                  compactLayout ? theme.spacing.lg : theme.spacing.xxl,
                  theme.spacing.sm,
                  compactLayout ? theme.spacing.lg : theme.spacing.xxl,
                  theme.spacing.sm,
                ),
          bodyPadding: showSectionNavigation && !showStandaloneShortcutEditor
              ? EdgeInsets.zero
              : EdgeInsets.fromLTRB(
                  mobileNavigation
                      ? 16
                      : compactLayout
                      ? theme.spacing.lg
                      : theme.spacing.xxl,
                  compactKeyboardLayout ? theme.spacing.sm : theme.spacing.md,
                  mobileNavigation
                      ? 16
                      : compactLayout
                      ? theme.spacing.lg
                      : theme.spacing.xxl,
                  compactKeyboardLayout ? theme.spacing.sm : theme.spacing.md,
                ),
          footerPadding: EdgeInsets.fromLTRB(
            compactLayout ? theme.spacing.lg : theme.spacing.xxl,
            mobileNavigation ? 8 : theme.spacing.md,
            compactLayout ? theme.spacing.lg : theme.spacing.xxl,
            mobileNavigation ? 8 : theme.spacing.md,
          ),
          body: showMobileSections
              ? _DefaultsMobileSections(
                  aiEntry: widget.aiSettings == null
                      ? null
                      : _buildAiEntry(context),
                  onSelected: (section) {
                    setState(() => _mobileSectionOpen = true);
                    _selectSection(section);
                  },
                )
              : _selectedSection == _DefaultsSection.ai &&
                    widget.aiSettings != null
              ? _DefaultsBodyLayout(
                  showNavigation: showSectionNavigation,
                  aiEntry: _buildAiEntry(context),
                  selectedSection: _selectedSection,
                  onSectionSelected: _selectSection,
                  child: ListenableBuilder(
                    listenable: widget.aiSettings!,
                    builder: (context, _) => AiSettingsDialog(
                      settings: widget.aiSettings!,
                      onSignIn: () => _selectSection(_DefaultsSection.data),
                      canSave: canConfirmSettings,
                      onDone: (saved) {
                        if (saved != null) {
                          AppNotifications.message(
                            context,
                            Localizations.localeOf(context).languageCode == 'zh'
                                ? 'AI 配置已保存'
                                : 'AI settings saved',
                            kind: AppNoticeKind.success,
                          );
                        }
                        if (saved == null) {
                          Navigator.of(context).pop();
                        } else {
                          unawaited(confirmSettings());
                        }
                      },
                    ),
                  ),
                )
              : showStandaloneShortcutEditor
              ? ShortcutEditorPanel(
                  config: _selectedKeybindings,
                  expandList: true,
                  showHeader: false,
                  showRestoreAction: !compactLayout,
                  onChanged: (value) {
                    setState(() {
                      _selectedKeybindings = value;
                    });
                  },
                )
              : showSectionNavigation &&
                    _selectedSection == _DefaultsSection.shortcuts
              ? _DefaultsBodyLayout(
                  showNavigation: showSectionNavigation,
                  aiEntry: widget.aiSettings == null
                      ? null
                      : _buildAiEntry(context),
                  selectedSection: _selectedSection,
                  onSectionSelected: _selectSection,
                  child: Padding(
                    key: const Key('defaults-shortcuts-tab-panel'),
                    padding: EdgeInsets.all(theme.spacing.xl),
                    child: ShortcutEditorPanel(
                      config: _selectedKeybindings,
                      expandList: true,
                      header: _DefaultsSectionIntro(
                        title: context.l10n.keyboardShortcuts,
                        description: context.l10n.keyboardShortcutsDescription,
                      ),
                      onChanged: (value) {
                        setState(() => _selectedKeybindings = value);
                      },
                    ),
                  ),
                )
              : _DefaultsBodyLayout(
                  showNavigation: showSectionNavigation,
                  aiEntry: widget.aiSettings == null
                      ? null
                      : _buildAiEntry(context),
                  selectedSection: _selectedSection,
                  onSectionSelected: _selectSection,
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: !mobileNavigation,
                    child: SingleChildScrollView(
                      key: const Key('defaults-appearance-scroll'),
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: showSectionNavigation
                          ? EdgeInsets.all(theme.spacing.xl)
                          : EdgeInsets.zero,
                      child: _DefaultsSectionColumn(
                        showAll: !showSectionContent,
                        selectedSection: _selectedSection,
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _DefaultsSectionMarker(
                            _DefaultsSection.general,
                          ),
                          if (!showSectionNavigation &&
                              !mobileNavigation &&
                              widget.aiSettings != null)
                            _buildAiEntry(context),
                          _buildGeneralSettings(
                            context,
                            desktopPresentation: showSectionNavigation,
                            effectiveProfile: effectiveProfile,
                            selectedDataApiConfiguration:
                                selectedDataApiConfiguration,
                          ),
                          AppPanel(
                            child: Column(
                              children: [
                                if (widget.localSessionsEnabled)
                                  SwitchListTile.adaptive(
                                    activeTrackColor: theme.accent,
                                    key: const Key('defaults-ssh-wrapper'),
                                    title: Text(context.l10n.sshWrapper),
                                    subtitle: Text(
                                      context.l10n.sshWrapperDescription,
                                    ),
                                    value: _selectedSshWrapper,
                                    onChanged: (value) => setState(
                                      () => _selectedSshWrapper = value,
                                    ),
                                  ),
                                SwitchListTile.adaptive(
                                  activeTrackColor: theme.accent,
                                  key: const Key('defaults-ssh-auto-inject'),
                                  title: Text(context.l10n.sshAutoInject),
                                  subtitle: Text(
                                    context.l10n.sshAutoInjectDescription,
                                  ),
                                  value: _selectedSshAutoInject,
                                  onChanged: (value) => setState(
                                    () => _selectedSshAutoInject = value,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: theme.spacing.lg),
                          const _DefaultsSectionMarker(
                            _DefaultsSection.appearance,
                          ),
                          if (showSectionNavigation) ...[
                            _DefaultsSectionIntro(
                              title: context.l10n.appearance,
                              description:
                                  context.l10n.appearanceSettingsDescription,
                            ),
                            SizedBox(height: theme.spacing.lg),
                          ],
                          if (!showSectionNavigation && !mobileNavigation) ...[
                            AppSectionHeader(title: context.l10n.appearance),
                            SizedBox(height: theme.spacing.sm),
                          ],
                          _SettingsRadioPanel<TerminalThemeMode>(
                            panelKey: const Key('defaults-appearance-options'),
                            compactOptions: showSectionNavigation,
                            groupValue: _selectedThemeMode,
                            onChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              setState(() {
                                _selectedThemeMode = value;
                              });
                            },
                            options: [
                              for (final themeMode in TerminalThemeMode.values)
                                _SettingsRadioOptionData<TerminalThemeMode>(
                                  tileKey: Key(
                                    'default-theme-option-${themeMode.name}',
                                  ),
                                  value: themeMode,
                                  title: context.l10n.themeModeName(
                                    themeMode.name,
                                  ),
                                  subtitle: mobileNavigation
                                      ? context.l10n.mobileThemeModeDescription(
                                          themeMode.name,
                                        )
                                      : context.l10n.themeModeDescription(
                                          themeMode.name,
                                        ),
                                ),
                            ],
                          ),
                          SizedBox(height: theme.spacing.xxl),
                          _MobileSettingsDisclosure(
                            title: context.l10n.terminalPreset,
                            children: [
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  effectiveProfile == null
                                      ? context.l10n.createProfileBeforeColors
                                      : context.l10n.applyPaletteToProfile(
                                          effectiveProfile.name,
                                        ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              SizedBox(height: theme.spacing.sm),
                              if (!mobileNavigation ||
                                  effectiveProfile != null) ...[
                                Semantics(
                                  label: context.l10n.filterTerminalPresets,
                                  container: true,
                                  explicitChildNodes: true,
                                  child: TextField(
                                    key: const Key(
                                      'defaults-terminal-preset-filter',
                                    ),
                                    textInputAction: TextInputAction.search,
                                    onTapOutside: (_) => FocusManager
                                        .instance
                                        .primaryFocus
                                        ?.unfocus(),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      filled: true,
                                      fillColor: theme.panel,
                                      prefixIcon: const Icon(AppIcons.search),
                                      labelText:
                                          context.l10n.filterTerminalPresets,
                                    ),
                                    onChanged: (value) {
                                      setState(() {
                                        _terminalPresetFilter = value;
                                      });
                                    },
                                  ),
                                ),
                                SizedBox(height: theme.spacing.sm),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final columnCount =
                                        constraints.maxWidth >= 560
                                        ? 3
                                        : constraints.maxWidth >= 340
                                        ? 2
                                        : 1;
                                    final cardWidth =
                                        (constraints.maxWidth -
                                            theme.spacing.lg *
                                                (columnCount - 1)) /
                                        columnCount;
                                    return Wrap(
                                      key: const Key(
                                        'defaults-terminal-preset-grid',
                                      ),
                                      spacing: theme.spacing.lg,
                                      runSpacing: theme.spacing.lg,
                                      children: [
                                        if (showCurrentPreset)
                                          _TerminalPresetChoice(
                                            key: const Key(
                                              'defaults-terminal-preset-current',
                                            ),
                                            width: cardWidth,
                                            label: context.l10n.keepCurrent,
                                            subtitle: selectedPreset == null
                                                ? context.l10n.customColors
                                                : context.l10n.currentlyPreset(
                                                    selectedPreset.name,
                                                  ),
                                            selected:
                                                _selectedTerminalPresetId ==
                                                null,
                                            enabled: effectiveProfile != null,
                                            previewColors:
                                                effectiveProfile == null
                                                ? const <String>[]
                                                : _previewColorsForPalette(
                                                    effectiveProfile
                                                        .appearance
                                                        .colors,
                                                  ),
                                            onPressed: () {
                                              setState(() {
                                                _selectedTerminalPresetId =
                                                    null;
                                              });
                                            },
                                          ),
                                        for (final preset
                                            in visibleTerminalPresets)
                                          _TerminalPresetChoice(
                                            key: Key(
                                              'defaults-terminal-preset-${preset.id}',
                                            ),
                                            width: cardWidth,
                                            label: preset.name,
                                            subtitle: context.l10n
                                                .themeModeName(
                                                  preset.tone.name,
                                                ),
                                            selected:
                                                _selectedTerminalPresetId ==
                                                preset.id,
                                            enabled: effectiveProfile != null,
                                            previewColors: preset.previewColors,
                                            onPressed: () {
                                              setState(() {
                                                _selectedTerminalPresetId =
                                                    preset.id;
                                              });
                                            },
                                          ),
                                        if (!showCurrentPreset &&
                                            visibleTerminalPresets.isEmpty)
                                          SizedBox(
                                            width: constraints.maxWidth,
                                            child: AppPanel(
                                              tone: AppPanelTone.elevated,
                                              padding: EdgeInsets.all(
                                                theme.spacing.md,
                                              ),
                                              child: Text(
                                                context.l10n
                                                    .noTerminalPresetsMatch(
                                                      _terminalPresetFilter,
                                                    ),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: theme.textSubtle,
                                                    ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                SizedBox(height: theme.spacing.lg),
                              ],
                            ],
                          ),
                          SizedBox(height: theme.spacing.sm),
                          AppSectionHeader(
                            compactDescription: true,
                            title: context.l10n.startup,
                            description: mobileNavigation
                                ? null
                                : context.l10n.startupLayoutDescription,
                          ),
                          SizedBox(height: theme.spacing.sm),
                          AppPanel(
                            key: const Key('defaults-layout-restore-panel'),
                            tone: AppPanelTone.panel,
                            clipBehavior: Clip.antiAlias,
                            padding: const EdgeInsets.all(1),
                            child: MergeSemantics(
                              child: SwitchListTile(
                                key: const Key('default-restore-layout'),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: theme.spacing.lg,
                                  vertical: theme.spacing.sm,
                                ),
                                title: Text(
                                  mobileNavigation
                                      ? context.l10n.mobileRestoreSessions
                                      : context.l10n.restoreTabsAndPanes,
                                  style: Theme.of(context).textTheme.bodyLarge
                                      ?.copyWith(
                                        color: theme.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                subtitle: Text(
                                  mobileNavigation
                                      ? context.l10n.mobileRestoreSessionsHelp
                                      : context
                                            .l10n
                                            .restoreTabsAndPanesDescription,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: theme.textSubtle),
                                ),
                                value: _selectedRestoreLayout,
                                onChanged: (value) {
                                  setState(() {
                                    _selectedRestoreLayout = value;
                                  });
                                },
                              ),
                            ),
                          ),
                          SizedBox(height: theme.spacing.lg),
                          const _DefaultsSectionMarker(
                            _DefaultsSection.shortcuts,
                          ),
                          if (!mobileNavigation && !showSectionNavigation) ...[
                            AppSectionHeader(
                              title: context.l10n.keyboardShortcuts,
                            ),
                            SizedBox(height: theme.spacing.sm),
                            _ShortcutSettingsEntry(
                              compact: compactLayout,
                              onPressed: () => _setShortcutEditorVisible(true),
                            ),
                            SizedBox(height: theme.spacing.xxl),
                          ],
                          const _DefaultsSectionMarker(
                            _DefaultsSection.security,
                          ),
                          if (showSectionNavigation) ...[
                            _DefaultsSectionIntro(
                              title: context.l10n.securityPermissions,
                              description:
                                  context.l10n.securityPermissionsDescription,
                            ),
                            SizedBox(height: theme.spacing.xl),
                            AppSectionHeader(
                              compactDescription: true,
                              title:
                                  context.l10n.sessionInteractionsPermissions,
                            ),
                            SizedBox(height: theme.spacing.sm),
                            _TerminalPermissionsPanel(
                              osc52Policy: _selectedOsc52Policy,
                              openUrlPolicy: _selectedOpenUrlPolicy,
                              requestAttentionPolicy:
                                  _selectedRequestAttentionPolicy,
                              selectedDetail: _selectedPermissionDetail,
                              reportVariableDecisionCount:
                                  _selectedReportVariableDecisions.length,
                              allowedReportVariableCount:
                                  allowedReportVariables,
                              deniedReportVariableCount: deniedReportVariables,
                              reportVariableManagementOpen:
                                  _showReportVariableManagement,
                              onOsc52Changed: (value) {
                                setState(() {
                                  _selectedOsc52Policy = value;
                                  _selectedPermissionDetail =
                                      _TerminalPermissionKind.osc52;
                                });
                              },
                              onOpenUrlChanged: (value) {
                                setState(() {
                                  _selectedOpenUrlPolicy = value;
                                  _selectedPermissionDetail =
                                      _TerminalPermissionKind.openUrl;
                                });
                              },
                              onRequestAttentionChanged: (value) {
                                setState(() {
                                  _selectedRequestAttentionPolicy = value;
                                  _selectedPermissionDetail =
                                      _TerminalPermissionKind.requestAttention;
                                });
                              },
                              onDetailSelected: (value) {
                                if (_selectedPermissionDetail == value) {
                                  return;
                                }
                                setState(() {
                                  _selectedPermissionDetail = value;
                                });
                              },
                              onManageReportVariables: () {
                                setState(() {
                                  _showReportVariableManagement =
                                      !_showReportVariableManagement;
                                });
                              },
                            ),
                          ] else ...[
                            _PermissionSummary<LocalTerminalOsc52Policy>(
                              key: const Key('defaults-osc52-options-summary'),
                              title: context.l10n.osc52Clipboard,
                              description:
                                  context.l10n.osc52ClipboardDescription,
                              value: _selectedOsc52Policy,
                              valueLabel:
                                  _selectedOsc52Policy ==
                                          LocalTerminalOsc52Policy.profile &&
                                      mobileNavigation
                                  ? context.l10n.mobileUseConnectionPolicy
                                  : context.l10n.osc52PolicyName(
                                      _selectedOsc52Policy.name,
                                    ),
                              panelKey: const Key('defaults-osc52-options'),
                              onChanged: (value) =>
                                  setState(() => _selectedOsc52Policy = value),
                              options: [
                                for (final policy
                                    in LocalTerminalOsc52Policy.values)
                                  _SettingsRadioOptionData<
                                    LocalTerminalOsc52Policy
                                  >(
                                    tileKey: Key(
                                      'default-osc52-policy-${policy.name}',
                                    ),
                                    value: policy,
                                    title: context.l10n.osc52PolicyName(
                                      policy.name,
                                    ),
                                    subtitle: context.l10n
                                        .osc52PolicyDescription(policy.name),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _PermissionSummary<LocalTerminalOpenUrlPolicy>(
                              key: const Key(
                                'defaults-open-url-options-summary',
                              ),
                              title: context.l10n.terminalUrlRequests,
                              description:
                                  context.l10n.terminalUrlRequestsDescription,
                              value: _selectedOpenUrlPolicy,
                              valueLabel: context.l10n.openUrlPolicyName(
                                _selectedOpenUrlPolicy.name,
                              ),
                              panelKey: const Key('defaults-open-url-options'),
                              onChanged: (value) => setState(
                                () => _selectedOpenUrlPolicy = value,
                              ),
                              options: [
                                for (final policy
                                    in LocalTerminalOpenUrlPolicy.values)
                                  _SettingsRadioOptionData<
                                    LocalTerminalOpenUrlPolicy
                                  >(
                                    tileKey: Key(
                                      'default-osc1337-open-url-policy-${policy.name}',
                                    ),
                                    value: policy,
                                    title: context.l10n.openUrlPolicyName(
                                      policy.name,
                                    ),
                                    subtitle: context.l10n
                                        .openUrlPolicyDescription(policy.name),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _PermissionSummary<
                              LocalTerminalRequestAttentionPolicy
                            >(
                              key: const Key(
                                'defaults-request-attention-options-summary',
                              ),
                              title: context.l10n.terminalAttentionRequests,
                              description:
                                  context.l10n.mobileAttentionDescription,
                              value: _selectedRequestAttentionPolicy,
                              valueLabel: context.l10n
                                  .requestAttentionPolicyName(
                                    _selectedRequestAttentionPolicy.name,
                                  ),
                              panelKey: const Key(
                                'defaults-request-attention-options',
                              ),
                              onChanged: (value) => setState(
                                () => _selectedRequestAttentionPolicy = value,
                              ),
                              options: [
                                for (final policy
                                    in LocalTerminalRequestAttentionPolicy
                                        .values)
                                  _SettingsRadioOptionData<
                                    LocalTerminalRequestAttentionPolicy
                                  >(
                                    tileKey: Key(
                                      'default-osc1337-request-attention-policy-${policy.name}',
                                    ),
                                    value: policy,
                                    title: context.l10n
                                        .requestAttentionPolicyName(
                                          policy.name,
                                        ),
                                    subtitle: context.l10n
                                        .mobileAttentionPolicyDescription(
                                          policy.name,
                                        ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            AppSectionHeader(
                              compactDescription: true,
                              title: context.l10n.terminalVariableReports,
                              description: context
                                  .l10n
                                  .terminalVariableReportsDescription,
                            ),
                            SizedBox(height: theme.spacing.sm),
                          ],
                          if (showSectionNavigation &&
                              _showReportVariableManagement)
                            SizedBox(height: theme.spacing.sm),
                          if (!showSectionNavigation ||
                              _showReportVariableManagement)
                            AppPanel(
                              key: showSectionNavigation
                                  ? const Key(
                                      'defaults-report-variable-management',
                                    )
                                  : const Key('defaults-report-variable-panel'),
                              tone: AppPanelTone.panel,
                              padding: EdgeInsets.all(theme.spacing.xl),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedReportVariableDecisions.isEmpty
                                        ? context.l10n.noRememberedDecisions
                                        : context.l10n
                                              .rememberedDecisionSummary(
                                                _selectedReportVariableDecisions
                                                    .length,
                                                allowedReportVariables,
                                                deniedReportVariables,
                                              ),
                                    key: showSectionNavigation
                                        ? const Key(
                                            'default-osc1337-report-variable-management-summary',
                                          )
                                        : const Key(
                                            'default-osc1337-report-variable-decision-summary',
                                          ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: theme.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  SizedBox(height: theme.spacing.xs),
                                  Text(
                                    context.l10n.forgettingDecisionsHelp,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: theme.textSubtle),
                                  ),
                                  if (reportVariableDecisionEntries
                                      .isNotEmpty) ...[
                                    SizedBox(height: theme.spacing.md),
                                    for (final entry
                                        in reportVariableDecisionEntries)
                                      Padding(
                                        padding: EdgeInsets.only(
                                          bottom: theme.spacing.xs,
                                        ),
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: theme.overlay.withValues(
                                              alpha: 0.34,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              theme.radius.md,
                                            ),
                                            border: Border.all(
                                              color: theme.border,
                                            ),
                                          ),
                                          child: Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              theme.spacing.md,
                                              theme.spacing.xs,
                                              theme.spacing.xs,
                                              theme.spacing.xs,
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    entry.key,
                                                    key: ValueKey<String>(
                                                      'default-osc1337-report-variable-name-${entry.key}',
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color:
                                                              theme.textPrimary,
                                                        ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: theme.spacing.sm,
                                                ),
                                                Text(
                                                  entry.value ==
                                                          LocalTerminalReportVariablePolicy
                                                              .allow
                                                      ? context.l10n.allow
                                                      : context.l10n.deny,
                                                  key: ValueKey<String>(
                                                    'default-osc1337-report-variable-policy-${entry.key}',
                                                  ),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: theme.textSubtle,
                                                      ),
                                                ),
                                                SizedBox(
                                                  width: theme.spacing.xs,
                                                ),
                                                IconButton(
                                                  key: ValueKey<String>(
                                                    'default-osc1337-report-variable-forget-${entry.key}',
                                                  ),
                                                  tooltip: context.l10n
                                                      .forgetDecisionFor(
                                                        entry.key,
                                                      ),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: () {
                                                    setState(() {
                                                      final next =
                                                          <
                                                              String,
                                                              LocalTerminalReportVariablePolicy
                                                            >{
                                                              ..._selectedReportVariableDecisions,
                                                            }
                                                            ..remove(entry.key);
                                                      _selectedReportVariableDecisions =
                                                          Map.unmodifiable(
                                                            next,
                                                          );
                                                    });
                                                  },
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                  SizedBox(height: theme.spacing.sm),
                                  AppActionButton(
                                    buttonKey: const Key(
                                      'default-osc1337-report-variable-forget-all',
                                    ),
                                    tone: AppActionTone.secondary,
                                    size: AppActionSize.compact,
                                    icon: Icons.restart_alt_rounded,
                                    label: context.l10n.forgetAllDecisions,
                                    onPressed:
                                        _selectedReportVariableDecisions.isEmpty
                                        ? null
                                        : () {
                                            setState(() {
                                              _selectedReportVariableDecisions =
                                                  const <
                                                    String,
                                                    LocalTerminalReportVariablePolicy
                                                  >{};
                                            });
                                          },
                                  ),
                                ],
                              ),
                            ),
                          SizedBox(height: theme.spacing.xxl),
                          const _DefaultsSectionMarker(_DefaultsSection.data),
                          if (showSectionNavigation) ...[
                            _DefaultsSectionIntro(
                              title: mobileNavigation
                                  ? context.l10n.mobileSync
                                  : context.l10n.dataService,
                              description: mobileNavigation
                                  ? context.l10n.mobileSyncDescription
                                  : widget.localDataApiAvailable
                                  ? context
                                        .l10n
                                        .dataServiceDescriptionLocalAvailable
                                  : context
                                        .l10n
                                        .dataServiceDescriptionRemoteOnly,
                            ),
                            SizedBox(height: theme.spacing.xl),
                          ] else if (!mobileNavigation)
                            AppSectionHeader(
                              compactDescription: true,
                              title: mobileNavigation
                                  ? context.l10n.mobileSync
                                  : context.l10n.dataService,
                              description: mobileNavigation
                                  ? context.l10n.mobileSyncDescription
                                  : widget.localDataApiAvailable
                                  ? context
                                        .l10n
                                        .dataServiceDescriptionLocalAvailable
                                  : context
                                        .l10n
                                        .dataServiceDescriptionRemoteOnly,
                            ),
                          const ApiSyncPanel(),
                          SizedBox(height: theme.spacing.sm),
                          if (_account == null)
                            _DataServiceStatusBanner(
                              deployment: _sourceDataApiDeployment,
                              localSessionsEnabled: widget.localSessionsEnabled,
                            ),
                          SizedBox(height: theme.spacing.sm),
                          Theme(
                            data: appConfigurationFormTheme(context),
                            child: Container(
                              key: const Key('defaults-data-api-panel'),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_account == null)
                                    AppGroupedSection(
                                      flat: false,
                                      title: context.l10n.mobileSync,
                                      padding: EdgeInsets.zero,
                                      children: [
                                        RadioGroup<DataApiDeployment>(
                                          groupValue:
                                              _selectedDataApiDeployment,
                                          onChanged: (deployment) {
                                            if (deployment == null ||
                                                _accountBusy ||
                                                _account != null) {
                                              return;
                                            }
                                            setState(() {
                                              _selectedDataApiDeployment =
                                                  deployment;
                                            });
                                          },
                                          child: AppPanel(
                                            padding: EdgeInsets.zero,
                                            clipBehavior: Clip.antiAlias,
                                            child: Column(
                                              children: [
                                                _DataServiceModeChoice(
                                                  tileKey: const Key(
                                                    'data-api-disabled',
                                                  ),
                                                  value: DataApiDeployment
                                                      .disabled,
                                                  title: mobileNavigation
                                                      ? context
                                                            .l10n
                                                            .mobileThisDevice
                                                      : widget
                                                            .localSessionsEnabled
                                                      ? context
                                                            .l10n
                                                            .localTerminal
                                                      : context
                                                            .l10n
                                                            .noDataService,
                                                  description: mobileNavigation
                                                      ? context
                                                            .l10n
                                                            .mobileLocalSyncHelp
                                                      : widget
                                                            .localSessionsEnabled
                                                      ? context
                                                            .l10n
                                                            .localTerminalNoApiDescription
                                                      : context
                                                            .l10n
                                                            .noDataServiceDescription,
                                                  selected:
                                                      _selectedDataApiDeployment ==
                                                      DataApiDeployment
                                                          .disabled,
                                                  active:
                                                      _sourceDataApiDeployment ==
                                                      DataApiDeployment
                                                          .disabled,
                                                ),
                                                if (widget
                                                    .localDataApiAvailable)
                                                  _DataServiceModeChoice(
                                                    tileKey: const Key(
                                                      'data-api-local',
                                                    ),
                                                    value:
                                                        DataApiDeployment.local,
                                                    title: context
                                                        .l10n
                                                        .bundledLocalService,
                                                    description: context
                                                        .l10n
                                                        .bundledLocalServiceDescription,
                                                    selected:
                                                        _selectedDataApiDeployment ==
                                                        DataApiDeployment.local,
                                                    active:
                                                        _sourceDataApiDeployment ==
                                                        DataApiDeployment.local,
                                                  ),
                                                _DataServiceModeChoice(
                                                  tileKey: const Key(
                                                    'data-api-remote',
                                                  ),
                                                  value:
                                                      DataApiDeployment.remote,
                                                  title: mobileNavigation
                                                      ? context
                                                            .l10n
                                                            .mobileSyncService
                                                      : context
                                                            .l10n
                                                            .remoteService,
                                                  description: mobileNavigation
                                                      ? context
                                                            .l10n
                                                            .mobileRemoteSyncHelp
                                                      : context
                                                            .l10n
                                                            .remoteServiceDescription,
                                                  selected:
                                                      _selectedDataApiDeployment ==
                                                      DataApiDeployment.remote,
                                                  active:
                                                      _sourceDataApiDeployment ==
                                                      DataApiDeployment.remote,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (_selectedDataApiDeployment ==
                                      DataApiDeployment.remote) ...[
                                    const SizedBox(height: 24),
                                    AppSettingsSection(
                                      title:
                                          Localizations.localeOf(
                                                context,
                                              ).languageCode ==
                                              'zh'
                                          ? (_account == null ? '连接服务' : '账户')
                                          : (_account == null
                                                ? 'Service'
                                                : 'Account'),
                                      children: [
                                        if (_accountBusy)
                                          const LinearProgressIndicator(),
                                        if (_accountError case final error?)
                                          Text(
                                            error,
                                            key: _accountErrorKey,
                                            style: TextStyle(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.error,
                                            ),
                                          ),
                                        if (_account case final account?) ...[
                                          Text(
                                            account.expiresAt.isAfter(
                                                  DateTime.now().toUtc(),
                                                )
                                                ? context.l10n.accountSignedIn
                                                : context
                                                      .l10n
                                                      .accountSessionExpired,
                                            key: const Key(
                                              'data-api-account-status',
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          SelectableText(
                                            account.username ??
                                                context
                                                    .l10n
                                                    .accountUsernameUnavailable,
                                            key: const Key(
                                              'data-api-account-username',
                                            ),
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleLarge,
                                          ),
                                          if (account.baseUri.origin !=
                                              Uri.parse(
                                                defaultRemoteDataApiBaseUrl,
                                              ).origin)
                                            SelectableText(
                                              account.baseUri.toString(),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: theme.textSubtle,
                                                  ),
                                            ),
                                          const Divider(height: 24),
                                          AppActionButton(
                                            buttonKey: const Key(
                                              'data-api-sign-out',
                                            ),
                                            tone: AppActionTone.ghost,
                                            label: context.l10n.accountSignOut,
                                            onPressed: _accountBusy
                                                ? null
                                                : () => _authenticate(
                                                    signOut: true,
                                                  ),
                                          ),
                                        ] else if (_accountLoadFailed) ...[
                                          AppActionButton(
                                            buttonKey: const Key(
                                              'data-api-sign-out',
                                            ),
                                            label: context.l10n.accountSignOut,
                                            onPressed: _accountBusy
                                                ? null
                                                : () => _authenticate(
                                                    signOut: true,
                                                  ),
                                          ),
                                        ] else if (!_accountBusy) ...[
                                          if (widget.accountManager == null &&
                                              _selectedDataApiConfiguration ==
                                                  _savedDataApiConfiguration)
                                            AppActionButton(
                                              buttonKey: const Key(
                                                'data-api-remote-reconnect',
                                              ),
                                              tone: AppActionTone.secondary,
                                              label: _remoteReconnectRequested
                                                  ? context
                                                        .l10n
                                                        .reconnectRequested
                                                  : context
                                                        .l10n
                                                        .reconnectSignIn,
                                              onPressed:
                                                  _remoteReconnectRequested
                                                  ? null
                                                  : () => setState(
                                                      () =>
                                                          _remoteReconnectRequested =
                                                              true,
                                                    ),
                                            ),
                                          Text(context.l10n.mobileSyncService),
                                          const SizedBox(height: 8),
                                          AppDropdownFormField<bool>(
                                            key: const Key(
                                              'sync-service-choice',
                                            ),
                                            initialValue: _customSyncService,
                                            isExpanded: true,
                                            decoration: const InputDecoration(),
                                            items: [
                                              const DropdownMenuItem(
                                                value: false,
                                                child: Text('Trail'),
                                              ),
                                              DropdownMenuItem(
                                                value: true,
                                                child: Text(
                                                  Localizations.localeOf(
                                                            context,
                                                          ).languageCode ==
                                                          'zh'
                                                      ? '第三方同步服务'
                                                      : 'Another sync service',
                                                ),
                                              ),
                                            ],
                                            onChanged: (value) => setState(() {
                                              _customSyncService =
                                                  value ?? false;
                                              _remoteAuthMethod =
                                                  _customSyncService
                                                  ? 'password'
                                                  : _defaultRemoteAuthMethod;
                                              _remoteReconnectRequested = true;
                                              if (_customSyncService &&
                                                  isDefaultDataService(
                                                    Uri.parse(
                                                      _remoteDataApiUrlController
                                                          .text,
                                                    ),
                                                  )) {
                                                _remoteDataApiUrlController
                                                    .clear();
                                              }
                                              if (!_customSyncService) {
                                                _remoteDataApiUrlController
                                                        .text =
                                                    defaultRemoteDataApiBaseUrl;
                                              }
                                            }),
                                          ),
                                          if (_customSyncService) ...[
                                            const SizedBox(height: 16),
                                            AppConfigurationField(
                                              subtleLabel: true,
                                              label:
                                                  context.l10n.remoteApiBaseUrl,
                                              stackedOnPhone: true,
                                              child: TextField(
                                                key: const Key(
                                                  'data-api-remote-url',
                                                ),
                                                controller:
                                                    _remoteDataApiUrlController,
                                                style:
                                                    dataServiceFieldTextStyle,
                                                onChanged: (_) => setState(
                                                  () =>
                                                      _remoteDataApiUrlEdited =
                                                          true,
                                                ),
                                                scrollPadding: EdgeInsets.only(
                                                  bottom: theme.spacing.xxl * 2,
                                                ),
                                                keyboardType: TextInputType.url,
                                                textInputAction:
                                                    TextInputAction.next,
                                                autocorrect: false,
                                                enableSuggestions: false,
                                                decoration:
                                                    _dataServiceInputDecoration(
                                                      context,
                                                      hintText:
                                                          'https://sync.example.com',
                                                      errorText:
                                                          _remoteDataApiUrlError,
                                                    ),
                                              ),
                                            ),
                                            SizedBox(height: theme.spacing.lg),
                                          ],
                                        ],
                                      ],
                                    ),
                                    if (_account != null &&
                                        widget.accountManager
                                            is DataApiOAuthAccountManager)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: OAuthSignInPanel(
                                          key: ValueKey(
                                            'linked-${_account!.baseUri}-${_account!.username}',
                                          ),
                                          baseUri: _account!.baseUri,
                                          accountManager:
                                              widget.accountManager!
                                                  as DataApiOAuthAccountManager,
                                        ),
                                      ),
                                    if (_account == null &&
                                        !_accountLoadFailed &&
                                        !_accountBusy &&
                                        (!_customSyncService ||
                                            _remoteDataApiUrlController.text
                                                .trim()
                                                .isNotEmpty))
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: OAuthSignInPanel(
                                          key: ValueKey(
                                            _remoteDataApiUrlController.text
                                                .trim(),
                                          ),
                                          baseUri:
                                              Uri.tryParse(
                                                _remoteDataApiUrlController.text
                                                    .trim(),
                                              ) ??
                                              Uri.parse(
                                                defaultRemoteDataApiBaseUrl,
                                              ),
                                          onAuthenticated: _authenticateOAuth,
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: theme.spacing.xxl),
                          if (widget.masterKeyRepository
                              case final repository?) ...[
                            _MobileSettingsDisclosure(
                              title: context.l10n.mobileAdvanced,
                              children: [
                                MasterKeyManagementPanel(
                                  repository: repository,
                                ),
                              ],
                            ),
                            SizedBox(height: theme.spacing.xxl),
                          ],
                          const _DefaultsSectionMarker(
                            _DefaultsSection.appearance,
                          ),
                          _MobileSettingsDisclosure(
                            title: context.l10n.mobileAdvanced,
                            children: [
                              AppSectionHeader(
                                compactDescription: true,
                                title: context.l10n.terminalCanvasInset,
                                description:
                                    context.l10n.terminalCanvasInsetDescription,
                              ),
                              SizedBox(height: theme.spacing.sm),
                              AppPanel(
                                key: const Key('defaults-canvas-inset-panel'),
                                tone: AppPanelTone.panel,
                                padding: EdgeInsets.all(theme.spacing.xl),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            context.l10n.viewportPadding,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: theme.textPrimary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        Text(
                                          '${_selectedTerminalViewportPadding.round()} px',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                color: theme.textMuted,
                                                fontWeight: FontWeight.w600,
                                                fontFamily: 'monospace',
                                              ),
                                        ),
                                      ],
                                    ),
                                    Semantics(
                                      container: true,
                                      label: context.l10n.viewportPadding,
                                      value: context.l10n.pixelCount(
                                        _selectedTerminalViewportPadding
                                            .round(),
                                      ),
                                      liveRegion: true,
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          activeTrackColor: theme.accent,
                                          inactiveTrackColor: theme.border,
                                          thumbColor: theme.accent,
                                          overlayColor: theme.focusRing
                                              .withValues(alpha: 0.14),
                                          valueIndicatorColor:
                                              theme.panelElevated,
                                          valueIndicatorTextStyle:
                                              Theme.of(
                                                context,
                                              ).textTheme.labelMedium?.copyWith(
                                                color: theme.textPrimary,
                                              ),
                                        ),
                                        // Contain the slider's value-indicator semantics.
                                        // https://github.com/flutter/flutter/issues/190357
                                        child: Overlay.wrap(
                                          alwaysSizeToContent: true,
                                          clipBehavior: Clip.none,
                                          child: Slider(
                                            key: const Key(
                                              'default-terminal-viewport-padding',
                                            ),
                                            value:
                                                _selectedTerminalViewportPadding,
                                            min: TerminalAppAppearance
                                                .minTerminalViewportPadding,
                                            max: TerminalAppAppearance
                                                .maxTerminalViewportPadding,
                                            divisions:
                                                (TerminalAppAppearance
                                                            .maxTerminalViewportPadding -
                                                        TerminalAppAppearance
                                                            .minTerminalViewportPadding)
                                                    .round(),
                                            label: context.l10n.pixelCount(
                                              _selectedTerminalViewportPadding
                                                  .round(),
                                            ),
                                            semanticFormatterCallback:
                                                (value) => context.l10n
                                                    .pixelCount(value.round()),
                                            onChanged: (value) {
                                              setState(() {
                                                _selectedTerminalViewportPadding =
                                                    value;
                                              });
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                    Center(
                                      child: Text(
                                        context.l10n.viewportPaddingRange(
                                          TerminalAppAppearance
                                              .minTerminalViewportPadding
                                              .round(),
                                          TerminalAppAppearance
                                              .maxTerminalViewportPadding
                                              .round(),
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: theme.textSubtle,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    SizedBox(height: theme.spacing.sm),
                                    Text(
                                      context.l10n.viewportPaddingDescription,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: theme.textSubtle),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          footer:
              _selectedSection == _DefaultsSection.ai ||
                  (showMobileSections && !hasChanges) ||
                  compactKeyboardLayout ||
                  (showStandaloneShortcutEditor && compactLayout)
              ? null
              : showStandaloneShortcutEditor
              ? Align(
                  alignment: Alignment.centerRight,
                  child: AppActionButton(
                    buttonKey: const Key('defaults-shortcuts-done'),
                    label: context.l10n.done,
                    onPressed: () => _setShortcutEditorVisible(false),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, _) {
                    final resetActions = Wrap(
                      key: const Key('defaults-footer-reset-actions'),
                      spacing: theme.spacing.sm,
                      runSpacing: theme.spacing.sm,
                      children: [
                        AppActionButton(
                          tone: AppActionTone.secondary,
                          size: AppActionSize.compact,
                          label: context.l10n.resetDefault,
                          onPressed: _selectedProfileId == null
                              ? null
                              : () {
                                  setState(() {
                                    _selectedProfileId = null;
                                    _selectedTerminalPresetId =
                                        _matchingPresetIdFor(
                                          _effectiveProfileFor(
                                            configuredProfileId: null,
                                            effectiveProfileId: widget
                                                .effectiveDefaultProfileId,
                                          ),
                                        );
                                  });
                                },
                        ),
                        AppActionButton(
                          tone: AppActionTone.secondary,
                          size: AppActionSize.compact,
                          label: context.l10n.resetTheme,
                          onPressed:
                              _selectedThemeMode == TerminalThemeMode.system &&
                                  _selectedTerminalViewportPadding ==
                                      TerminalAppAppearance
                                          .defaultTerminalViewportPadding
                              ? null
                              : () {
                                  setState(() {
                                    _selectedThemeMode =
                                        TerminalThemeMode.system;
                                    _selectedTerminalViewportPadding =
                                        TerminalAppAppearance
                                            .defaultTerminalViewportPadding;
                                  });
                                },
                        ),
                      ],
                    );
                    final VoidCallback? saveSelection =
                        canConfirmSettings && hasChanges
                        ? confirmSettings
                        : null;
                    final confirmationActions = Wrap(
                      key: const Key('defaults-footer-confirmation-actions'),
                      spacing: theme.spacing.sm,
                      runSpacing: theme.spacing.sm,
                      children: [
                        AppActionButton(
                          buttonKey: const Key('defaults-cancel'),
                          tone: AppActionTone.secondary,
                          label: context.l10n.cancel,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        AppActionButton(
                          buttonKey: const Key('defaults-save'),
                          label: _requiresRemoteLogin
                              ? (_remoteAuthMethod != 'password'
                                    ? context.l10n.appleSignIn
                                    : context.l10n.passwordSignIn)
                              : context.l10n.saveChanges,
                          onPressed: saveSelection,
                        ),
                      ],
                    );
                    final resets = resetActions.children
                        .cast<AppActionButton>()
                        .toList();
                    final resetMenu = PopupMenuButton<int>(
                      popUpAnimationStyle: appDialogAnimation(context),
                      key: Key(
                        mobileNavigation
                            ? 'defaults-mobile-reset-menu'
                            : 'defaults-reset-menu',
                      ),
                      tooltip: context.l10n.reset,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text('${context.l10n.reset}…'),
                      ),
                      onSelected: (index) => resets[index].onPressed?.call(),
                      itemBuilder: (context) => [
                        for (var index = 0; index < resets.length; index++)
                          PopupMenuItem(
                            value: index,
                            enabled: resets[index].onPressed != null,
                            child: Text(resets[index].label!),
                          ),
                      ],
                    );
                    if (context.usesMobileNavigation) {
                      return Row(
                        children: [
                          resetMenu,
                          SizedBox(width: theme.spacing.sm),
                          Expanded(child: confirmationActions.children.last),
                        ],
                      );
                    }
                    return OverflowBar(
                      alignment: MainAxisAlignment.spaceBetween,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: theme.spacing.md,
                      overflowSpacing: theme.spacing.md,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            resetMenu,
                            SizedBox(width: theme.spacing.sm),
                            Flexible(
                              child: Text(
                                hasChanges
                                    ? context.l10n.settingsUnsavedChanges
                                    : '',
                                key: const Key('defaults-change-status'),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: theme.textSubtle),
                              ),
                            ),
                          ],
                        ),
                        confirmationActions,
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

String _defaultsSectionTitle(BuildContext context, _DefaultsSection section) =>
    switch (section) {
      _DefaultsSection.ai => 'AI',
      _DefaultsSection.general => context.l10n.general,
      _DefaultsSection.appearance => context.l10n.appearance,
      _DefaultsSection.shortcuts =>
        context.usesMobileNavigation
            ? context.l10n.mobileExternalKeyboard
            : context.l10n.keyboardShortcuts,
      _DefaultsSection.security => context.l10n.securityPermissions,
      _DefaultsSection.data =>
        context.usesMobileNavigation
            ? context.l10n.mobileSync
            : context.l10n.dataService,
    };

class _DefaultsMobileSections extends StatelessWidget {
  const _DefaultsMobileSections({required this.onSelected, this.aiEntry});

  final Widget? aiEntry;

  final ValueChanged<_DefaultsSection> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget row(_DefaultsSection section, IconData icon) => ListTile(
      key: Key('defaults-section-${section.name}'),
      horizontalTitleGap: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: SizedBox(width: 28, child: Icon(icon)),
      title: Text(_defaultsSectionTitle(context, section)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => onSelected(section),
    );
    Widget group(List<Widget> rows) => Material(
      color: context.groupedSurface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: .5, thickness: .5, indent: 56),
            rows[i],
          ],
        ],
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          key: const Key('defaults-mobile-sections'),
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
          children: [
            group([
              row(_DefaultsSection.general, AppIcons.general),
              ?aiEntry,
              row(_DefaultsSection.appearance, AppIcons.appearance),
              row(_DefaultsSection.security, AppIcons.security),
            ]),
            const SizedBox(height: 24),
            group([
              row(_DefaultsSection.data, AppIcons.data),
              row(_DefaultsSection.shortcuts, AppIcons.shortcuts),
            ]),
          ],
        ),
      ),
    );
  }
}

class _DefaultsBodyLayout extends StatelessWidget {
  const _DefaultsBodyLayout({
    required this.showNavigation,
    this.aiEntry,
    required this.selectedSection,
    required this.onSectionSelected,
    required this.child,
  });

  final Widget? aiEntry;
  final bool showNavigation;
  final _DefaultsSection selectedSection;
  final ValueChanged<_DefaultsSection> onSectionSelected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!showNavigation) {
      return child;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 210,
          child: _DefaultsSectionNavigation(
            aiEntry: aiEntry,
            selectedSection: selectedSection,
            onSectionSelected: onSectionSelected,
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: ColoredBox(
            color: context.appTheme.canvas,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DefaultsSectionNavigation extends StatefulWidget {
  const _DefaultsSectionNavigation({
    this.aiEntry,
    required this.selectedSection,
    required this.onSectionSelected,
  });

  final Widget? aiEntry;
  final _DefaultsSection selectedSection;
  final ValueChanged<_DefaultsSection> onSectionSelected;

  @override
  State<_DefaultsSectionNavigation> createState() =>
      _DefaultsSectionNavigationState();
}

class _DefaultsSectionNavigationState
    extends State<_DefaultsSectionNavigation> {
  final List<FocusNode> _focusNodes = [
    for (final _ in _DefaultsSection.values) FocusNode(),
  ];

  String _query = '';

  void _select(_DefaultsSection section) {
    widget.onSectionSelected(section);
    _focusNodes[section.index].requestFocus();
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final items =
        <({_DefaultsSection section, IconData icon, String label, Key key})>[
          (
            section: _DefaultsSection.general,
            icon: AppIcons.general,
            label: context.l10n.general,
            key: const Key('defaults-section-general'),
          ),
          (
            section: _DefaultsSection.appearance,
            icon: AppIcons.appearance,
            label: context.l10n.appearance,
            key: const Key('defaults-section-appearance'),
          ),
          (
            section: _DefaultsSection.shortcuts,
            icon: AppIcons.shortcuts,
            label: context.l10n.keyboardShortcuts,
            key: const Key('defaults-section-shortcuts'),
          ),
          (
            section: _DefaultsSection.security,
            icon: AppIcons.security,
            label: context.l10n.securityPermissions,
            key: const Key('defaults-section-security'),
          ),
          (
            section: _DefaultsSection.data,
            icon: AppIcons.data,
            label: context.l10n.dataService,
            key: const Key('defaults-section-data'),
          ),
        ];
    return ColoredBox(
      color: theme.chrome,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.sm,
          vertical: theme.spacing.lg,
        ),
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final direction = switch (event.logicalKey) {
              LogicalKeyboardKey.arrowDown => 1,
              LogicalKeyboardKey.arrowUp => -1,
              _ => 0,
            };
            if (direction == 0) return KeyEventResult.ignored;
            final order = [
              _DefaultsSection.general,
              if (widget.aiEntry != null) _DefaultsSection.ai,
              _DefaultsSection.appearance,
              _DefaultsSection.shortcuts,
              _DefaultsSection.security,
              _DefaultsSection.data,
            ];
            final index = (order.indexOf(widget.selectedSection) + direction)
                .clamp(0, order.length - 1);
            _select(order[index]);
            return KeyEventResult.handled;
          },
          child: SingleChildScrollView(
            child: FocusTraversalGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('defaults-settings-search'),
                    decoration: InputDecoration(
                      hintText: context.l10n.findSettings,
                      prefixIcon: const Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                  SizedBox(height: theme.spacing.md),
                  for (final item in items.where(
                    (item) =>
                        _query.isEmpty ||
                        '${item.label} ${_defaultsSectionSearchTerms(context, item.section)}'
                            .toLowerCase()
                            .contains(_query),
                  )) ...[
                    _DefaultsSectionNavigationItem(
                      key: item.key,
                      icon: item.icon,
                      label: item.label,
                      selected: item.section == widget.selectedSection,
                      focusNode: _focusNodes[item.section.index],
                      onPressed: () => _select(item.section),
                    ),
                    SizedBox(height: theme.spacing.xs),
                    if (item.section == _DefaultsSection.general &&
                        widget.aiEntry != null) ...[
                      _DefaultsSectionNavigationItem(
                        key: const Key('defaults-ai-settings'),
                        icon: Icons.auto_awesome_outlined,
                        label: 'AI',
                        selected: widget.selectedSection == _DefaultsSection.ai,
                        focusNode: _focusNodes[_DefaultsSection.ai.index],
                        onPressed: () => _select(_DefaultsSection.ai),
                      ),
                      SizedBox(height: theme.spacing.xs),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DefaultsSectionNavigationItem extends StatelessWidget {
  const _DefaultsSectionNavigationItem({
    super.key,
    required this.icon,
    required this.focusNode,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final FocusNode focusNode;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final radius = BorderRadius.circular(theme.radius.md);
    final foreground = theme.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? theme.selected : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          autofocus: selected,
          focusNode: focusNode,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: context.adaptiveControlHeight(32),
            ),
            child: Row(
              children: [
                SizedBox(width: theme.spacing.md),
                Icon(icon, size: AppIconSize.navigation, color: foreground),
                SizedBox(width: theme.spacing.md),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: foreground,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                SizedBox(width: theme.spacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bounded settings group. Layout comes from the field row and the theme;
/// mobile disclosures keep their native presentation without another surface.
class _DefaultsSettingsGroup extends StatelessWidget {
  const _DefaultsSettingsGroup({
    required this.groupKey,
    required this.decorated,
    required this.title,
    required this.child,
  });

  final Key groupKey;
  final bool decorated;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: groupKey,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AppSettingsSection(title: title, children: [child]),
    );
  }
}

class _DefaultsSectionIntro extends StatelessWidget {
  const _DefaultsSectionIntro({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => AppSectionHeader(
    title: title,
    description: description,
    compactDescription: true,
  );
}

class _TerminalPermissionsPanel extends StatelessWidget {
  const _TerminalPermissionsPanel({
    required this.osc52Policy,
    required this.openUrlPolicy,
    required this.requestAttentionPolicy,
    required this.selectedDetail,
    required this.reportVariableDecisionCount,
    required this.allowedReportVariableCount,
    required this.deniedReportVariableCount,
    required this.reportVariableManagementOpen,
    required this.onOsc52Changed,
    required this.onOpenUrlChanged,
    required this.onRequestAttentionChanged,
    required this.onDetailSelected,
    required this.onManageReportVariables,
  });

  final LocalTerminalOsc52Policy osc52Policy;
  final LocalTerminalOpenUrlPolicy openUrlPolicy;
  final LocalTerminalRequestAttentionPolicy requestAttentionPolicy;
  final _TerminalPermissionKind selectedDetail;
  final int reportVariableDecisionCount;
  final int allowedReportVariableCount;
  final int deniedReportVariableCount;
  final bool reportVariableManagementOpen;
  final ValueChanged<LocalTerminalOsc52Policy> onOsc52Changed;
  final ValueChanged<LocalTerminalOpenUrlPolicy> onOpenUrlChanged;
  final ValueChanged<LocalTerminalRequestAttentionPolicy>
  onRequestAttentionChanged;
  final ValueChanged<_TerminalPermissionKind> onDetailSelected;
  final VoidCallback onManageReportVariables;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final reportSummary = reportVariableDecisionCount == 0
        ? context.l10n.noRememberedDecisions
        : context.l10n.rememberedDecisionSummary(
            reportVariableDecisionCount,
            allowedReportVariableCount,
            deniedReportVariableCount,
          );
    final detail = switch (selectedDetail) {
      _TerminalPermissionKind.osc52 => (
        title: context.l10n.osc52Clipboard,
        protocol: 'OSC 52',
        policy: context.l10n.osc52PolicyName(osc52Policy.name),
        recommended: osc52Policy == LocalTerminalOsc52Policy.profile,
        risk: switch (osc52Policy) {
          LocalTerminalOsc52Policy.disabled ||
          LocalTerminalOsc52Policy.ask => _PermissionRisk.low,
          LocalTerminalOsc52Policy.profile => _PermissionRisk.medium,
          LocalTerminalOsc52Policy.allow => _PermissionRisk.high,
        },
        description: context.l10n.osc52PolicyDescription(osc52Policy.name),
        recommendation: context.l10n.permissionRecommendation('osc52'),
      ),
      _TerminalPermissionKind.openUrl => (
        title: context.l10n.terminalUrlRequests,
        protocol: 'OSC 1337 OpenURL',
        policy: context.l10n.openUrlPolicyName(openUrlPolicy.name),
        recommended: openUrlPolicy == LocalTerminalOpenUrlPolicy.ask,
        risk: switch (openUrlPolicy) {
          LocalTerminalOpenUrlPolicy.disabled => _PermissionRisk.low,
          LocalTerminalOpenUrlPolicy.ask => _PermissionRisk.medium,
        },
        description: context.l10n.openUrlPolicyDescription(openUrlPolicy.name),
        recommendation: context.l10n.permissionRecommendation('openUrl'),
      ),
      _TerminalPermissionKind.requestAttention => (
        title: context.l10n.terminalAttentionRequests,
        protocol: 'OSC 1337 RequestAttention',
        policy: context.l10n.requestAttentionPolicyName(
          requestAttentionPolicy.name,
        ),
        recommended:
            requestAttentionPolicy ==
            LocalTerminalRequestAttentionPolicy.disabled,
        risk: switch (requestAttentionPolicy) {
          LocalTerminalRequestAttentionPolicy.disabled => _PermissionRisk.low,
          LocalTerminalRequestAttentionPolicy.allow => _PermissionRisk.medium,
        },
        description: context.l10n.requestAttentionPolicyDescription(
          requestAttentionPolicy.name,
        ),
        recommendation: context.l10n.permissionRecommendation('attention'),
      ),
    };
    final policyList = AppPanel(
      tone: AppPanelTone.panel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(theme.radius.md),
        child: Column(
          children: [
            _PermissionPolicyRow<LocalTerminalOsc52Policy>(
              panelKey: const Key('defaults-osc52-options'),
              dropdownKey: const Key('defaults-osc52-policy-dropdown'),
              icon: Icons.content_paste_outlined,
              title: context.l10n.osc52Clipboard,
              description: context.l10n.osc52ClipboardDescription,
              protocol: 'OSC 52',
              selected: selectedDetail == _TerminalPermissionKind.osc52,
              value: osc52Policy,
              values: LocalTerminalOsc52Policy.values,
              labelFor: (value) => context.l10n.osc52PolicyName(value.name),
              optionKeyFor: (value) =>
                  Key('default-osc52-policy-${value.name}'),
              onChanged: onOsc52Changed,
              onFocused: () => onDetailSelected(_TerminalPermissionKind.osc52),
            ),
            const Divider(height: 1),
            _PermissionPolicyRow<LocalTerminalOpenUrlPolicy>(
              panelKey: const Key('defaults-open-url-options'),
              dropdownKey: const Key('defaults-open-url-policy-dropdown'),
              icon: Icons.link_rounded,
              title: context.l10n.terminalUrlRequests,
              description: context.l10n.terminalUrlRequestsDescription,
              protocol: 'OSC 1337 OpenURL',
              selected: selectedDetail == _TerminalPermissionKind.openUrl,
              value: openUrlPolicy,
              values: LocalTerminalOpenUrlPolicy.values,
              labelFor: (value) => context.l10n.openUrlPolicyName(value.name),
              optionKeyFor: (value) =>
                  Key('default-osc1337-open-url-policy-${value.name}'),
              onChanged: onOpenUrlChanged,
              onFocused: () =>
                  onDetailSelected(_TerminalPermissionKind.openUrl),
            ),
            const Divider(height: 1),
            _PermissionPolicyRow<LocalTerminalRequestAttentionPolicy>(
              panelKey: const Key('defaults-request-attention-options'),
              dropdownKey: const Key(
                'defaults-request-attention-policy-dropdown',
              ),
              icon: Icons.notifications_none_rounded,
              title: context.l10n.terminalAttentionRequests,
              description: (context.usesMobileNavigation
                  ? context.l10n.mobileAttentionDescription
                  : context.l10n.terminalAttentionRequestsDescription),
              protocol: 'OSC 1337 RequestAttention',
              selected:
                  selectedDetail == _TerminalPermissionKind.requestAttention,
              value: requestAttentionPolicy,
              values: LocalTerminalRequestAttentionPolicy.values,
              labelFor: (value) =>
                  context.l10n.requestAttentionPolicyName(value.name),
              optionKeyFor: (value) =>
                  Key('default-osc1337-request-attention-policy-${value.name}'),
              onChanged: onRequestAttentionChanged,
              onFocused: () =>
                  onDetailSelected(_TerminalPermissionKind.requestAttention),
            ),
            const Divider(height: 1),
            KeyedSubtree(
              key: const Key('defaults-report-variable-panel'),
              child: _ReportVariablesRow(
                summary: reportSummary,
                expanded: reportVariableManagementOpen,
                onPressed: onManageReportVariables,
              ),
            ),
          ],
        ),
      ),
    );
    final detailPanel = _PermissionDetail(
      title: detail.title,
      protocol: detail.protocol,
      policy: detail.policy,
      recommended: detail.recommended,
      risk: detail.risk,
      description: detail.description,
      recommendation: detail.recommendation,
    );
    return KeyedSubtree(
      key: const Key('defaults-terminal-permissions-panel'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 680) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                policyList,
                SizedBox(height: theme.spacing.sm),
                detailPanel,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: policyList),
              SizedBox(width: theme.spacing.sm),
              Expanded(flex: 2, child: detailPanel),
            ],
          );
        },
      ),
    );
  }
}

class _PermissionPolicyRow<T extends Enum> extends StatelessWidget {
  const _PermissionPolicyRow({
    required this.panelKey,
    required this.dropdownKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.protocol,
    required this.selected,
    required this.value,
    required this.values,
    required this.labelFor,
    required this.optionKeyFor,
    required this.onChanged,
    required this.onFocused,
  });

  final Key panelKey;
  final Key dropdownKey;
  final IconData icon;
  final String title;
  final String description;
  final String protocol;
  final bool selected;
  final T value;
  final List<T> values;
  final String Function(T value) labelFor;
  final Key Function(T value) optionKeyFor;
  final ValueChanged<T> onChanged;
  final VoidCallback onFocused;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: theme.spacing.xs),
          child: Icon(icon, size: 22, color: theme.textMuted),
        ),
        SizedBox(width: theme.spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: theme.spacing.xs),
              Text(
                description,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
              ),
              SizedBox(height: theme.spacing.xs),
              Text(
                '${context.l10n.protocol}: $protocol',
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: theme.textSubtle),
              ),
            ],
          ),
        ),
      ],
    );
    final dropdown = Semantics(
      label: '$title, ${labelFor(value)}',
      child: Focus(
        onFocusChange: (focused) {
          if (focused) {
            onFocused();
          }
        },
        child: SizedBox(
          width: MediaQuery.textScalerOf(context).scale(136).clamp(136, 240),
          child: KeyedSubtree(
            key: dropdownKey,
            child: AppDropdownFormField<T>(
              key: ValueKey<T>(value),
              initialValue: value,
              isExpanded: true,
              decoration: InputDecoration(filled: true, fillColor: theme.panel),
              items: [
                for (final option in values)
                  DropdownMenuItem<T>(
                    key: optionKeyFor(option),
                    value: option,
                    child: Text(
                      labelFor(option),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (next) {
                if (next != null) {
                  onChanged(next);
                }
              },
            ),
          ),
        ),
      ),
    );
    return KeyedSubtree(
      key: panelKey,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: selected ? theme.selected : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? theme.selected : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: InkWell(
          onTap: onFocused,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: theme.spacing.lg,
              vertical: theme.spacing.lg,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 440 ||
                    MediaQuery.textScalerOf(context).scale(13) > 19.5) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      text,
                      SizedBox(height: theme.spacing.md),
                      Align(alignment: Alignment.centerRight, child: dropdown),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: text),
                    SizedBox(width: theme.spacing.md),
                    dropdown,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionDetail extends StatelessWidget {
  const _PermissionDetail({
    required this.title,
    required this.protocol,
    required this.policy,
    required this.recommended,
    required this.risk,
    required this.description,
    required this.recommendation,
  });

  final String title;
  final String protocol;
  final String policy;
  final bool recommended;
  final _PermissionRisk risk;
  final String description;
  final String recommendation;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final riskColor = switch (risk) {
      _PermissionRisk.low => theme.success,
      _PermissionRisk.medium => theme.warning,
      _PermissionRisk.high => theme.danger,
    };
    return AppPanel(
      key: const Key('defaults-permission-detail'),
      tone: AppPanelTone.selected,
      border: Border.all(color: theme.focusRing.withValues(alpha: 0.24)),
      padding: EdgeInsets.symmetric(
        horizontal: theme.spacing.lg,
        vertical: theme.spacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: theme.accent),
              SizedBox(width: theme.spacing.sm),
              Expanded(
                child: Text(
                  context.l10n.securityImpact,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: theme.spacing.lg),
          Text(
            title,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: theme.spacing.xs),
          Text(
            protocol,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: theme.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: theme.spacing.lg),
          const Divider(height: 1),
          SizedBox(height: theme.spacing.lg),
          _PermissionDetailField(
            label: context.l10n.currentPolicy,
            value: policy,
            icon: Icons.verified_user_outlined,
            valueColor: theme.textPrimary,
            badge: recommended ? context.l10n.recommendedSetting : null,
          ),
          SizedBox(height: theme.spacing.lg),
          _PermissionDetailField(
            label: context.l10n.riskLevel,
            value: context.l10n.riskLevelName(risk.name),
            icon: switch (risk) {
              _PermissionRisk.low => AppIcons.security,
              _PermissionRisk.medium => Icons.warning_amber_rounded,
              _PermissionRisk.high => Icons.error_outline_rounded,
            },
            valueColor: riskColor,
            iconColor: riskColor,
          ),
          SizedBox(height: theme.spacing.lg),
          _PermissionDetailField(
            label: context.l10n.behaviorBoundary,
            value: description,
            icon: Icons.rule_outlined,
            valueColor: theme.textMuted,
          ),
          SizedBox(height: theme.spacing.lg),
          _PermissionDetailField(
            label: context.l10n.recommendation,
            value: recommendation,
            icon: Icons.recommend_outlined,
            valueColor: theme.textMuted,
          ),
        ],
      ),
    );
  }
}

class _PermissionDetailField extends StatelessWidget {
  const _PermissionDetailField({
    required this.label,
    required this.value,
    required this.icon,
    required this.valueColor,
    this.iconColor,
    this.badge,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color valueColor;
  final Color? iconColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: theme.spacing.xs),
          child: Icon(icon, size: 14, color: iconColor ?? theme.textSubtle),
        ),
        SizedBox(width: theme.spacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: theme.textSubtle,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: theme.spacing.xs),
              Wrap(
                spacing: theme.spacing.sm,
                runSpacing: theme.spacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    value,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: valueColor),
                  ),
                  if (badge != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.selected.withValues(alpha: 0.44),
                        borderRadius: BorderRadius.circular(theme.radius.sm),
                        border: Border.all(
                          color: theme.focusRing.withValues(alpha: 0.42),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: theme.spacing.sm,
                          vertical: theme.spacing.xs / 2,
                        ),
                        child: Text(
                          badge!,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: theme.accent,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReportVariablesRow extends StatelessWidget {
  const _ReportVariablesRow({
    required this.summary,
    required this.expanded,
    required this.onPressed,
  });

  final String summary;
  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final description = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.terminal_rounded, size: 22, color: theme.textMuted),
        SizedBox(width: theme.spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OSC 1337 ReportVariable',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: theme.spacing.xs),
              Text(
                context.l10n.terminalVariableReportsDescription,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
              ),
              SizedBox(height: theme.spacing.xs),
              Text(
                summary,
                key: const Key(
                  'default-osc1337-report-variable-decision-summary',
                ),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: theme.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final action = AppActionButton(
      buttonKey: const Key('defaults-manage-report-variables'),
      tone: AppActionTone.secondary,
      size: AppActionSize.compact,
      icon: expanded ? Icons.expand_less_rounded : AppIcons.general,
      label: context.l10n.manageDecisions,
      onPressed: onPressed,
    );
    return Padding(
      padding: EdgeInsets.all(theme.spacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520 ||
              MediaQuery.textScalerOf(context).scale(13) > 17) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                description,
                SizedBox(height: theme.spacing.md),
                Align(alignment: AlignmentDirectional.centerEnd, child: action),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: description),
              SizedBox(width: theme.spacing.md),
              action,
            ],
          );
        },
      ),
    );
  }
}

class _ShortcutSettingsEntry extends StatelessWidget {
  const _ShortcutSettingsEntry({
    required this.compact,
    required this.onPressed,
  });

  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(theme.radius.md);
    return AppPanel(
      tone: AppPanelTone.panel,
      borderRadius: radius,
      child: Semantics(
        button: true,
        label: context.l10n.manageShortcuts,
        hint: context.l10n.keyboardShortcutsNavigationDescription,
        child: InkWell(
          key: const Key('defaults-shortcuts-entry'),
          borderRadius: radius,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 64 : 72),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: theme.spacing.md,
                vertical: theme.spacing.sm,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.keyboard_rounded,
                    size: 20,
                    color: theme.textMuted,
                  ),
                  SizedBox(width: theme.spacing.md),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.keyboardShortcuts,
                          style: textTheme.bodyMedium?.copyWith(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: theme.spacing.xs),
                        Text(
                          context.l10n.keyboardShortcutsNavigationDescription,
                          maxLines: compact ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: theme.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: theme.spacing.md),
                  if (!compact)
                    Text(
                      context.l10n.manageShortcuts,
                      style: textTheme.labelLarge?.copyWith(
                        color: theme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  SizedBox(width: theme.spacing.xs),
                  Icon(Icons.chevron_right_rounded, color: theme.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfilesNotice extends StatelessWidget {
  const _ProfilesNotice({
    required this.effectiveProfile,
    required this.onOpenProfiles,
  });

  final TerminalProfile? effectiveProfile;
  final VoidCallback? onOpenProfiles;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final summary = Text(
      context.l10n.configurationProfileDetails,
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
    );
    final profile = effectiveProfile;
    final action = profile == null
        ? null
        : AppActionButton(
            buttonKey: const Key('defaults-open-profiles'),
            tooltip: context.l10n.editProfileInProfiles(profile.name),
            tone: AppActionTone.ghost,
            size: AppActionSize.compact,
            label: context.l10n.editProfile,
            onPressed: onOpenProfiles,
          );
    return LayoutBuilder(
      key: const Key('defaults-profiles-notice'),
      builder: (context, constraints) {
        if (action == null) return summary;
        if (constraints.maxWidth < 420 ||
            MediaQuery.textScalerOf(context).scale(13) > 19.5) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              summary,
              SizedBox(height: theme.spacing.sm),
              action,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: summary),
            SizedBox(width: theme.spacing.md),
            action,
          ],
        );
      },
    );
  }
}

class _SettingsRadioOptionData<T> {
  const _SettingsRadioOptionData({
    required this.tileKey,
    required this.value,
    required this.title,
    required this.subtitle,
  });

  final Key tileKey;
  final T value;
  final String title;
  final String subtitle;
}

class _SettingsRadioPanel<T> extends StatelessWidget {
  const _SettingsRadioPanel({
    required this.panelKey,
    required this.groupValue,
    required this.onChanged,
    required this.options,
    this.compactOptions = false,
  });

  final bool compactOptions;
  final Key panelKey;
  final T groupValue;
  final ValueChanged<T?> onChanged;
  final List<_SettingsRadioOptionData<T>> options;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final panel = AppPanel(
      key: panelKey,
      tone: AppPanelTone.panel,
      borderRadius: BorderRadius.circular(theme.radius.lg),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(1),
      child: RadioGroup<T>(
        groupValue: groupValue,
        onChanged: onChanged,
        child: Column(
          children: [
            for (var index = 0; index < options.length; index++) ...[
              AppCompactRadioTile<T>(
                tileKey: options[index].tileKey,
                grouped: true,
                value: options[index].value,
                title: Text(options[index].title),
                subtitle: Text(options[index].subtitle),
              ),
              if (index != options.length - 1)
                Divider(
                  height: 1,
                  indent: theme.spacing.lg,
                  endIndent: theme.spacing.lg,
                ),
            ],
          ],
        ),
      ),
    );
    if (!compactOptions) return panel;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 540 ||
            MediaQuery.textScalerOf(context).scale(13) > 17) {
          return panel;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              key: panelKey,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.chrome,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  for (var index = 0; index < options.length; index++) ...[
                    if (index > 0)
                      Container(
                        width: 1,
                        height: 16,
                        color:
                            options[index - 1].value != groupValue &&
                                options[index].value != groupValue
                            ? theme.border
                            : Colors.transparent,
                      ),
                    Expanded(
                      child: Semantics(
                        selected: options[index].value == groupValue,
                        child: Container(
                          decoration: BoxDecoration(
                            color: options[index].value == groupValue
                                ? theme.panel
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: options[index].value == groupValue
                                ? [
                                    BoxShadow(
                                      color: Theme.of(
                                        context,
                                      ).shadowColor.withValues(alpha: 0.12),
                                      blurRadius: 3,
                                      offset: const Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          child: TextButton(
                            key: options[index].tileKey,
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  options[index].value == groupValue
                                  ? theme.accent
                                  : theme.textPrimary,
                            ),
                            onPressed: () => onChanged(options[index].value),
                            child: Center(child: Text(options[index].title)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: theme.spacing.sm),
            Text(
              options
                  .firstWhere((option) => option.value == groupValue)
                  .subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
            ),
          ],
        );
      },
    );
  }
}

class _DataServiceModeChoice extends StatelessWidget {
  const _DataServiceModeChoice({
    required this.tileKey,
    required this.value,
    required this.title,
    required this.description,
    required this.selected,
    required this.active,
  });

  final Key tileKey;
  final DataApiDeployment value;
  final String title;
  final String description;
  final bool selected;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final apple = context.usesMobileNavigation;
    if (apple) {
      return AppCompactRadioTile<DataApiDeployment>(
        tileKey: tileKey,
        value: value,
        title: Text(
          title,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w400,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(description, style: Theme.of(context).textTheme.bodySmall),
            if (selected && !active)
              Text(
                context.l10n.settingsUnsavedChanges,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: theme.textMuted),
              ),
          ],
        ),
      );
    }
    final titleWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: theme.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (active && !selected) ...[
          SizedBox(height: theme.spacing.xs),
          Text(
            context.l10n.currentMode,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: theme.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleWidget,
        SizedBox(height: theme.spacing.xs),
        Text(
          description,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
        ),
        if (selected && !active)
          Padding(
            padding: EdgeInsets.only(top: theme.spacing.xs),
            child: Text(
              context.l10n.settingsUnsavedChanges,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: theme.accent),
            ),
          ),
      ],
    );
    return Material(
      key: Key('data-api-${value.name}-surface'),
      color: selected ? theme.selected.withValues(alpha: 0.5) : theme.panel,
      child: RadioListTile<DataApiDeployment>(
        key: tileKey,
        shape: Border(bottom: BorderSide(color: theme.border, width: 0.5)),
        value: value,
        title: content,
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }
}

class _DataServiceStatusBanner extends StatelessWidget {
  const _DataServiceStatusBanner({
    required this.deployment,
    required this.localSessionsEnabled,
  });

  final DataApiDeployment deployment;
  final bool localSessionsEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final serviceName =
        context.usesMobileNavigation && deployment == DataApiDeployment.disabled
        ? context.l10n.mobileThisDevice
        : _dataServiceName(
            context.l10n,
            deployment,
            localSessionsEnabled: localSessionsEnabled,
          );
    final icon = switch (deployment) {
      DataApiDeployment.disabled => Icons.computer_rounded,
      DataApiDeployment.local => AppIcons.server,
      DataApiDeployment.remote => Icons.cloud_outlined,
    };
    return Semantics(
      key: const Key('data-api-active-deployment'),
      container: true,
      label: context.l10n.activeDataService(serviceName),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: theme.spacing.sm),
        child: Row(
          children: [
            Icon(icon, size: 18, color: theme.textSubtle),
            SizedBox(width: theme.spacing.sm),
            Expanded(
              child: Text(
                context.l10n.activeNow(serviceName),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _defaultProfileSubtitle(TerminalProfile profile) {
  if (!profile.isSsh) {
    return profile.shell;
  }
  final connection = profile.connection;
  final host = connection.host.contains(':')
      ? '[${connection.host}]'
      : connection.host;
  return 'SSH • ${connection.user}@$host:${connection.port}';
}

String _dataServiceName(
  AppLocalizations l10n,
  DataApiDeployment deployment, {
  required bool localSessionsEnabled,
}) {
  return switch (deployment) {
    DataApiDeployment.disabled =>
      localSessionsEnabled ? l10n.localTerminal : l10n.noDataService,
    DataApiDeployment.local => l10n.bundledLocalService,
    DataApiDeployment.remote => l10n.remoteService,
  };
}

String themeModeLabel(TerminalThemeMode mode) {
  return switch (mode) {
    TerminalThemeMode.system => 'System',
    TerminalThemeMode.light => 'Light',
    TerminalThemeMode.dark => 'Dark',
  };
}

String osc52PolicyLabel(LocalTerminalOsc52Policy policy) {
  return switch (policy) {
    LocalTerminalOsc52Policy.disabled => 'Deny',
    LocalTerminalOsc52Policy.profile => 'Profile',
    LocalTerminalOsc52Policy.allow => 'Allow',
    LocalTerminalOsc52Policy.ask => 'Ask',
  };
}

String osc52PolicyDescription(LocalTerminalOsc52Policy policy) {
  return switch (policy) {
    LocalTerminalOsc52Policy.disabled =>
      'Block OSC 52 clipboard copy and paste-read requests.',
    LocalTerminalOsc52Policy.profile =>
      'Allow clipboard writes and prompt before paste-read requests.',
    LocalTerminalOsc52Policy.allow =>
      'Allow trusted terminal sessions to use OSC 52 without prompting.',
    LocalTerminalOsc52Policy.ask =>
      'Prompt before each OSC 52 clipboard write or paste-read request.',
  };
}

String openUrlPolicyLabel(LocalTerminalOpenUrlPolicy policy) {
  return switch (policy) {
    LocalTerminalOpenUrlPolicy.disabled => 'Deny',
    LocalTerminalOpenUrlPolicy.ask => 'Ask every time',
  };
}

String openUrlPolicyDescription(LocalTerminalOpenUrlPolicy policy) {
  return switch (policy) {
    LocalTerminalOpenUrlPolicy.disabled =>
      'Block every OSC 1337 OpenURL request without showing a dialog.',
    LocalTerminalOpenUrlPolicy.ask =>
      'Require confirmation for each accepted request from the active terminal.',
  };
}

String requestAttentionPolicyLabel(LocalTerminalRequestAttentionPolicy policy) {
  return switch (policy) {
    LocalTerminalRequestAttentionPolicy.disabled => 'Deny',
    LocalTerminalRequestAttentionPolicy.allow => 'Allow with limits',
  };
}

String requestAttentionPolicyDescription(
  LocalTerminalRequestAttentionPolicy policy,
) {
  return switch (policy) {
    LocalTerminalRequestAttentionPolicy.disabled =>
      'Block OSC 1337 RequestAttention. Cancellation requests are still honored.',
    LocalTerminalRequestAttentionPolicy.allow =>
      'Allow rate-limited Dock attention and a short cursor-local visual effect.',
  };
}

List<String> _previewColorsForPalette(TerminalColorPalette palette) {
  final resolved = palette.resolveWith();
  return <String>[
    resolved.special.foreground!,
    resolved.special.background!,
    resolved.normal.red!,
    resolved.normal.green!,
    resolved.normal.blue!,
    resolved.bright.yellow!,
    resolved.special.cursor!,
    resolved.special.selection!,
  ];
}

class _TerminalPresetChoice extends StatelessWidget {
  const _TerminalPresetChoice({
    super.key,
    required this.width,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.previewColors,
    required this.onPressed,
  });

  final double width;
  final String label;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final List<String> previewColors;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textTheme = Theme.of(context).textTheme;
    final foreground = enabled ? theme.textPrimary : theme.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? context.l10n.selectedTerminalPreset(label) : label,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(theme.radius.md),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 120),
          width: width,
          constraints: const BoxConstraints(minHeight: 68),
          padding: EdgeInsets.all(theme.spacing.md),
          decoration: BoxDecoration(
            color: theme.panel,
            borderRadius: BorderRadius.circular(theme.radius.md),
            border: Border.all(
              color: selected ? theme.focusRing : theme.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_rounded, size: 15, color: theme.focusRing),
                ],
              ),
              SizedBox(height: theme.spacing.xs),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: enabled ? theme.textSubtle : theme.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: theme.spacing.sm),
              Row(
                children: [
                  for (final color in previewColors.take(6))
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: theme.spacing.xs / 2),
                        child: _TerminalPresetSwatch(color: color),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TerminalPresetSwatch extends StatelessWidget {
  const _TerminalPresetSwatch({required this.color});

  final String color;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: terminalViewportColorFromHex(color) ?? Colors.transparent,
        borderRadius: BorderRadius.circular(theme.radius.sm / 2),
        border: Border.all(color: theme.borderStrong.withValues(alpha: 0.56)),
      ),
      child: const SizedBox(height: 16),
    );
  }
}

/// Progressive disclosure is only used on compact touch windows. Values remain
/// in the parent form, so closing a disclosure never discards pending edits.
class _MobileSettingsDisclosure extends StatelessWidget {
  const _MobileSettingsDisclosure({
    required this.title,
    required this.children,
  });
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => AppGroupedSection(
    flat: !context.usesAppleGroups,
    children: [
      ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        initiallyExpanded: !context.usesMobileNavigation,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        title: Text(title, style: Theme.of(context).textTheme.bodyLarge),
        childrenPadding: const EdgeInsets.all(16),
        children: children,
      ),
    ],
  );
}

/// Choosing a policy stages it in the parent; dismissing never changes it.
class _PermissionSummary<T> extends StatelessWidget {
  const _PermissionSummary({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.valueLabel,
    required this.options,
    required this.onChanged,
    required this.panelKey,
  });
  final String title;
  final String description;
  final String valueLabel;
  final T value;
  final List<_SettingsRadioOptionData<T>> options;
  final ValueChanged<T> onChanged;
  final Key panelKey;
  @override
  Widget build(BuildContext context) => AppGroupedSection(
    flat: true,
    children: [
      ListTile(
        minTileHeight: 72,
        title: Text(title, style: const TextStyle(fontSize: 17)),
        subtitle: Text(valueLabel, style: const TextStyle(fontSize: 15)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final selected = await Navigator.of(context).push<T>(
            MaterialPageRoute(
              builder: (pageContext) => Scaffold(
                backgroundColor: pageContext.groupedBackground,
                appBar: AppBar(
                  title: Text(title),
                  backgroundColor: pageContext.groupedBackground,
                ),
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(description),
                    const SizedBox(height: 24),
                    _SettingsRadioPanel<T>(
                      panelKey: panelKey,
                      groupValue: value,
                      onChanged: (next) {
                        if (next != null) Navigator.of(pageContext).pop(next);
                      },
                      options: options,
                    ),
                  ],
                ),
              ),
            ),
          );
          if (selected != null && context.mounted) onChanged(selected);
        },
      ),
    ],
  );
}

String _defaultsSectionSearchTerms(
  BuildContext context,
  _DefaultsSection section,
) => switch (section) {
  _DefaultsSection.general =>
    '${context.l10n.configurationLanguage} ${context.l10n.preferredTerminalMode} ${context.l10n.defaultProfile}',
  _DefaultsSection.appearance =>
    '${context.l10n.terminalPreset} ${context.l10n.terminalCanvasInset}',
  _DefaultsSection.shortcuts => context.l10n.keyboardShortcutsDescription,
  _DefaultsSection.security =>
    '${context.l10n.osc52Clipboard} ${context.l10n.terminalUrlRequests} ${context.l10n.terminalAttentionRequests}',
  _DefaultsSection.data =>
    '${context.l10n.mobileSyncService} ${context.l10n.remoteService}',
  _DefaultsSection.ai => 'AI',
};
