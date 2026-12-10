import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_ui.dart';
import '../../ui/components/app_scroll_edge_fade.dart';
import '../terminal/terminal_viewport_colors.dart';
import 'profile_models.dart';
import 'utils/hex_color_utils.dart';
import 'widgets/color_picker_palette.dart';
import 'widgets/color_setting_row.dart';
import 'widgets/settings_section.dart';
import 'widgets/toggle_setting_row.dart';

List<String> _normalizedTagsFromText(String text) {
  final tags = <String>[];
  final seen = <String>{};
  for (final rawTag in text.split(',')) {
    final tag = rawTag.trim();
    if (tag.isEmpty) {
      continue;
    }
    if (!seen.add(tag.toLowerCase())) {
      continue;
    }
    tags.add(tag);
  }
  return tags;
}

List<TerminalProfileTrigger> _triggersFromText(String text) {
  final triggers = <TerminalProfileTrigger>[];
  final lines = text.split('\n');
  for (var index = 0; index < lines.length; index += 1) {
    final line = lines[index].trim();
    if (line.isEmpty) {
      continue;
    }
    final separator = line.indexOf('=>');
    final pattern = (separator == -1 ? line : line.substring(0, separator))
        .trim();
    final actionText = separator == -1
        ? 'notify'
        : line.substring(separator + 2).trim();
    if (pattern.isEmpty) {
      throw FormatException('Line ${index + 1}: trigger regex is required.');
    }
    try {
      RegExp(pattern);
    } on FormatException {
      throw FormatException('Line ${index + 1}: invalid trigger regex.');
    }
    if (actionText.isEmpty || actionText.toLowerCase() == 'notify') {
      if (triggers.length >= maxTerminalProfileTriggers) {
        throw const FormatException(
          'Use $maxTerminalProfileTriggers triggers or fewer.',
        );
      }
      triggers.add(TerminalProfileTrigger(pattern: pattern));
      continue;
    }
    final normalizedAction = actionText.toLowerCase();
    if (normalizedAction.startsWith('send:')) {
      final value = _unescapeTriggerValue(actionText.substring(5).trimLeft());
      if (value.isEmpty) {
        throw FormatException('Line ${index + 1}: send text is required.');
      }
      if (triggers.length >= maxTerminalProfileTriggers) {
        throw const FormatException(
          'Use $maxTerminalProfileTriggers triggers or fewer.',
        );
      }
      triggers.add(
        TerminalProfileTrigger(
          pattern: pattern,
          action: TerminalProfileTriggerAction.sendText,
          value: value,
        ),
      );
      continue;
    }
    throw FormatException(
      'Line ${index + 1}: use notify or send: response text.',
    );
  }
  return triggers;
}

String? _triggerLinesError(String text) {
  try {
    _triggersFromText(text);
    return null;
  } on FormatException catch (error) {
    return error.message;
  }
}

String _triggerLineFor(TerminalProfileTrigger trigger) {
  return switch (trigger.action) {
    TerminalProfileTriggerAction.notify => '${trigger.pattern} => notify',
    TerminalProfileTriggerAction.sendText =>
      '${trigger.pattern} => send: ${_escapeTriggerValue(trigger.value ?? '')}',
  };
}

List<TerminalProfileSwitchRule> _switchRulesFromText(String text) {
  final rules = <TerminalProfileSwitchRule>[];
  final lines = text.split('\n');
  for (var index = 0; index < lines.length; index += 1) {
    final line = lines[index].trim();
    if (line.isEmpty) {
      continue;
    }
    final separator = line.indexOf(':');
    if (separator == -1) {
      throw FormatException(
        'Line ${index + 1}: use host:, user:, or dir: before the pattern.',
      );
    }
    final kind = _switchRuleKindFromText(line.substring(0, separator));
    final pattern = line.substring(separator + 1).trim();
    if (kind == null) {
      throw FormatException(
        'Line ${index + 1}: use host, user, or dir as the rule type.',
      );
    }
    if (pattern.isEmpty) {
      throw FormatException('Line ${index + 1}: pattern is required.');
    }
    if (rules.length >= maxTerminalProfileSwitchRules) {
      throw const FormatException(
        'Use $maxTerminalProfileSwitchRules switching rules or fewer.',
      );
    }
    rules.add(TerminalProfileSwitchRule(kind: kind, pattern: pattern));
  }
  return rules;
}

String? _switchRuleLinesError(String text) {
  try {
    _switchRulesFromText(text);
    return null;
  } on FormatException catch (error) {
    return error.message;
  }
}

String? _localizedProfileRuleError(BuildContext context, String? error) {
  if (error == null) return null;
  final l10n = context.l10n;
  if (error == 'Use $maxTerminalProfileTriggers triggers or fewer.') {
    return l10n.profileTriggerLimit(maxTerminalProfileTriggers);
  }
  if (error == 'Use $maxTerminalProfileSwitchRules switching rules or fewer.') {
    return l10n.profileSwitchLimit(maxTerminalProfileSwitchRules);
  }
  final match = RegExp(r'^Line (\d+): (.*)$').firstMatch(error);
  if (match == null) return error;
  final reason = switch (match.group(2)) {
    'trigger regex is required.' => l10n.profileTriggerPatternRequired,
    'invalid trigger regex.' => l10n.profileTriggerPatternInvalid,
    'send text is required.' => l10n.profileTriggerTextRequired,
    'use notify or send: response text.' => l10n.profileTriggerActionInvalid,
    'use host:, user:, or dir: before the pattern.' =>
      l10n.profileSwitchPrefixRequired,
    'use host, user, or dir as the rule type.' => l10n.profileSwitchKindInvalid,
    'pattern is required.' => l10n.profileSwitchPatternRequired,
    _ => match.group(2)!,
  };
  return l10n.profileRuleLineError(int.parse(match.group(1)!), reason);
}

TerminalProfileSwitchRuleKind? _switchRuleKindFromText(String value) {
  return switch (value.trim().toLowerCase()) {
    'host' || 'hostname' => TerminalProfileSwitchRuleKind.hostname,
    'user' || 'username' => TerminalProfileSwitchRuleKind.username,
    'dir' || 'directory' || 'cwd' => TerminalProfileSwitchRuleKind.directory,
    _ => null,
  };
}

String _switchRuleLineFor(TerminalProfileSwitchRule rule) {
  final kind = switch (rule.kind) {
    TerminalProfileSwitchRuleKind.hostname => 'host',
    TerminalProfileSwitchRuleKind.username => 'user',
    TerminalProfileSwitchRuleKind.directory => 'dir',
  };
  return '$kind: ${rule.pattern}';
}

String _escapeTriggerValue(String value) {
  return value
      .replaceAll(r'\', r'\\')
      .replaceAll('\r', r'\r')
      .replaceAll('\n', r'\n');
}

String _unescapeTriggerValue(String value) {
  final buffer = StringBuffer();
  for (var index = 0; index < value.length; index += 1) {
    final character = value[index];
    if (character != r'\' || index == value.length - 1) {
      buffer.write(character);
      continue;
    }
    index += 1;
    final escaped = value[index];
    buffer.write(switch (escaped) {
      'n' => '\n',
      'r' => '\r',
      r'\' => r'\',
      _ => escaped,
    });
  }
  return buffer.toString();
}

class _ColorFieldSpec {
  const _ColorFieldSpec({
    required this.group,
    required this.slot,
    required this.label,
  });

  final String group;
  final String slot;
  final String label;

  String get fieldKey => '$group.$slot';

  String get debugLabel => switch (group) {
    'special' => 'profile-editor-color-$slot',
    _ => 'profile-editor-color-$group-$slot',
  };

  Key get inputKey => switch (group) {
    'special' => Key('profile-editor-color-$slot'),
    _ => Key('profile-editor-color-$group-$slot'),
  };

  Key get swatchKey => switch (group) {
    'special' => Key('profile-editor-swatch-$slot'),
    _ => Key('profile-editor-swatch-$group-$slot'),
  };

  Key get pickKey => switch (group) {
    'special' => Key('profile-editor-pick-$slot'),
    _ => Key('profile-editor-pick-$group-$slot'),
  };

  Key get resetKey => switch (group) {
    'special' => Key('profile-editor-reset-$slot'),
    _ => Key('profile-editor-reset-$group-$slot'),
  };
}

const List<_ColorFieldSpec> _specialColorFieldSpecs = <_ColorFieldSpec>[
  _ColorFieldSpec(group: 'special', slot: 'foreground', label: 'Foreground'),
  _ColorFieldSpec(group: 'special', slot: 'background', label: 'Background'),
  _ColorFieldSpec(group: 'special', slot: 'cursor', label: 'Cursor color'),
  _ColorFieldSpec(
    group: 'special',
    slot: 'selection',
    label: 'Selection color',
  ),
  _ColorFieldSpec(group: 'special', slot: 'tab', label: 'Tab color'),
];

const List<_ColorFieldSpec> _normalAnsiColorFieldSpecs = <_ColorFieldSpec>[
  _ColorFieldSpec(group: 'normal', slot: 'black', label: 'Black'),
  _ColorFieldSpec(group: 'normal', slot: 'red', label: 'Red'),
  _ColorFieldSpec(group: 'normal', slot: 'green', label: 'Green'),
  _ColorFieldSpec(group: 'normal', slot: 'yellow', label: 'Yellow'),
  _ColorFieldSpec(group: 'normal', slot: 'blue', label: 'Blue'),
  _ColorFieldSpec(group: 'normal', slot: 'magenta', label: 'Magenta'),
  _ColorFieldSpec(group: 'normal', slot: 'cyan', label: 'Cyan'),
  _ColorFieldSpec(group: 'normal', slot: 'white', label: 'White'),
];

const List<_ColorFieldSpec> _brightAnsiColorFieldSpecs = <_ColorFieldSpec>[
  _ColorFieldSpec(group: 'bright', slot: 'black', label: 'Bright black'),
  _ColorFieldSpec(group: 'bright', slot: 'red', label: 'Bright red'),
  _ColorFieldSpec(group: 'bright', slot: 'green', label: 'Bright green'),
  _ColorFieldSpec(group: 'bright', slot: 'yellow', label: 'Bright yellow'),
  _ColorFieldSpec(group: 'bright', slot: 'blue', label: 'Bright blue'),
  _ColorFieldSpec(group: 'bright', slot: 'magenta', label: 'Bright magenta'),
  _ColorFieldSpec(group: 'bright', slot: 'cyan', label: 'Bright cyan'),
  _ColorFieldSpec(group: 'bright', slot: 'white', label: 'Bright white'),
];

const List<_ColorFieldSpec> _allColorFieldSpecs = <_ColorFieldSpec>[
  ..._specialColorFieldSpecs,
  ..._normalAnsiColorFieldSpecs,
  ..._brightAnsiColorFieldSpecs,
];

enum _ProfileEditorSection {
  general,
  startup,
  terminal,
  appearance,
  keys,
  automation,
  advanced,
}

class _ProfileEditorSectionSpec {
  const _ProfileEditorSectionSpec({
    required this.section,
    required this.label,
    required this.icon,
    this.searchTerms = const <String>[],
  });

  final _ProfileEditorSection section;
  final String label;
  final IconData icon;
  final List<String> searchTerms;
}

const List<_ProfileEditorSectionSpec>
_profileEditorSections = <_ProfileEditorSectionSpec>[
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.general,
    label: 'General',
    icon: AppIcons.profile,
    searchTerms: ['name', 'tags', 'identity', '名称 标签 身份'],
  ),
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.startup,
    label: 'Startup',
    icon: AppIcons.startup,
    searchTerms: [
      'shell',
      'program',
      'working directory',
      'arguments',
      'environment',
      'cwd',
      '程序 工作目录 启动参数 环境变量',
    ],
  ),
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.terminal,
    label: 'Terminal',
    icon: AppIcons.terminal,
    searchTerms: ['emulation', 'scrollback', 'retention', '终端仿真 回滚 回滚行数 保留'],
  ),
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.appearance,
    label: 'Appearance',
    icon: AppIcons.appearance,
    searchTerms: [
      'font',
      'typography',
      'fallback',
      'theme',
      'colors',
      'ansi',
      'cursor',
      '字体 字号 备用字体 主题 配色 颜色 光标',
    ],
  ),
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.keys,
    label: 'Keys',
    icon: AppIcons.shortcuts,
    searchTerms: ['selection', 'copy on select', 'option drag', '选择 选中复制 拖拽'],
  ),
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.automation,
    label: 'Automation',
    icon: AppIcons.automation,
    searchTerms: [
      'triggers',
      'notify',
      'send text',
      'automatic profile switching',
      'profile switching',
      '触发器 通知 发送文本 自动切换',
    ],
  ),
  _ProfileEditorSectionSpec(
    section: _ProfileEditorSection.advanced,
    label: 'Advanced',
    icon: AppIcons.advanced,
    searchTerms: [
      'shell integration',
      'prompt marks',
      'badges',
      'command navigation',
      '命令导航 提示符 标记 徽章 Shell 集成',
    ],
  ),
];

class ProfileEditorDialog extends StatefulWidget {
  const ProfileEditorDialog({
    super.key,
    required this.initialValue,
    this.title,
    this.saveWhenPristine = true,
  });

  final TerminalProfile initialValue;
  final String? title;
  final bool saveWhenPristine;

  @override
  State<ProfileEditorDialog> createState() => _ProfileEditorDialogState();
}

class _ProfileEditorDialogState extends State<ProfileEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final List<TextEditingController> _argControllers = [];
  final List<_EnvEntryControllers> _envControllers = [];
  final List<TextEditingController> _fallbackControllers = [];
  final _scrollController = ScrollController();
  final GlobalKey<State<StatefulWidget>> _generalSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-general-anchor',
  );
  final GlobalKey<State<StatefulWidget>> _startupSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-startup-anchor',
  );
  final GlobalKey<State<StatefulWidget>> _terminalSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-terminal-anchor',
  );
  final GlobalKey<State<StatefulWidget>> _appearanceSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-appearance-anchor',
  );
  final GlobalKey<State<StatefulWidget>> _keysSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-keys-anchor',
  );
  final GlobalKey<State<StatefulWidget>> _automationSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-automation-anchor',
  );
  final GlobalKey<State<StatefulWidget>> _advancedSectionKey = GlobalKey(
    debugLabel: 'profile-editor-section-advanced-anchor',
  );
  final Map<String, TextEditingController> _colorControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _colorFocusNodes = <String, FocusNode>{};
  final Map<String, String?> _colorErrors = <String, String?>{
    for (final spec in _allColorFieldSpecs) spec.fieldKey: null,
  };

  late final TextEditingController _nameController;
  late final TextEditingController _tagsController;
  late final TextEditingController _triggersController;
  late final TextEditingController _switchRulesController;
  late final TextEditingController _shellController;
  late final TextEditingController _cwdController;
  late final TextEditingController _scrollbackController;
  late final TextEditingController _fontFamilyController;
  late final TextEditingController _fontSizeController;
  late final TextEditingController _lineHeightController;
  late final TextEditingController _sectionSearchController;
  late final FocusNode _nameFocusNode;
  late final FocusNode _tagsFocusNode;
  late final FocusNode _triggersFocusNode;
  late final FocusNode _switchRulesFocusNode;
  late final FocusNode _shellFocusNode;
  late final FocusNode _scrollbackFocusNode;
  late final FocusNode _fontFamilyFocusNode;
  late final FocusNode _fontSizeFocusNode;
  late final FocusNode _lineHeightFocusNode;
  late final FocusNode _sectionSearchFocusNode;
  late final Map<_ProfileEditorSection, FocusNode> _sectionNavFocusNodes;

  late TerminalEmulation _terminalEmulation;
  late bool _shellIntegrationEnabled;
  late TerminalCursorShape _cursorShape;
  late bool _cursorBlink;
  late bool _copyOnSelect;
  late bool _altClickMovesCursor;
  late TerminalOptionDragMode _optionDragMode;

  bool _didAttemptSave = false;
  bool _didEdit = false;
  bool _allowClose = false;
  late bool _fallbackFontsExpanded;
  bool _customColorsExpanded = false;
  String _sectionSearchQuery = '';
  _ProfileEditorSection _activeSection = _ProfileEditorSection.general;

  @override
  void initState() {
    super.initState();
    final profile = widget.initialValue;
    _nameController = _trackedController(text: profile.name);
    _tagsController = _trackedController(text: profile.tags.join(', '));
    _triggersController = _trackedController(
      text: profile.triggers.map(_triggerLineFor).join('\n'),
    );
    _switchRulesController = _trackedController(
      text: profile.switchRules.map(_switchRuleLineFor).join('\n'),
    );
    _shellController = _trackedController(text: profile.shell);
    _cwdController = _trackedController(text: profile.cwd ?? '');
    _scrollbackController = _trackedController(
      text: profile.scrollbackLines.toString(),
    );
    _fontFamilyController = _trackedController(
      text: profile.appearance.font.family,
    );
    _fontSizeController = _trackedController(
      text: profile.appearance.font.size.toString(),
    );
    _lineHeightController = _trackedController(
      text: profile.appearance.font.lineHeight.toString(),
    );
    _sectionSearchController = TextEditingController();
    _nameFocusNode = FocusNode(debugLabel: 'profile-editor-name');
    _tagsFocusNode = FocusNode(debugLabel: 'profile-editor-tags');
    _triggersFocusNode = FocusNode(debugLabel: 'profile-editor-triggers');
    _switchRulesFocusNode = FocusNode(
      debugLabel: 'profile-editor-switch-rules',
    );
    _shellFocusNode = FocusNode(debugLabel: 'profile-editor-shell');
    _scrollbackFocusNode = FocusNode(debugLabel: 'profile-editor-scrollback');
    _fontFamilyFocusNode = FocusNode(debugLabel: 'profile-editor-font-family');
    _fontSizeFocusNode = FocusNode(debugLabel: 'profile-editor-font-size');
    _lineHeightFocusNode = FocusNode(
      debugLabel: 'profile-editor-font-line-height',
    );
    _sectionSearchFocusNode = FocusNode(
      debugLabel: 'profile-editor-section-search',
    );
    _sectionNavFocusNodes = {
      for (final spec in _profileEditorSections)
        spec.section: FocusNode(
          debugLabel: 'profile-editor-nav-${spec.section.name}',
        ),
    };
    for (final spec in _allColorFieldSpecs) {
      _colorControllers[spec.fieldKey] = _trackedController(
        text: _colorValueForSpec(profile.appearance.colors, spec) ?? '',
      );
      _colorFocusNodes[spec.fieldKey] = FocusNode(debugLabel: spec.debugLabel);
    }

    for (final arg in profile.launch.args) {
      _argControllers.add(_trackedController(text: arg));
    }
    for (final entry in profile.launch.env.entries) {
      _envControllers.add(_trackedEnvEntry(key: entry.key, value: entry.value));
    }
    for (final fallback in profile.appearance.font.fallback) {
      _fallbackControllers.add(_trackedController(text: fallback));
    }
    _fallbackFontsExpanded = false;

    _terminalEmulation = profile.terminalEmulation;
    _shellIntegrationEnabled = profile.sessionConfig.shellIntegration.enabled;
    _cursorShape = profile.appearance.cursor.shape;
    _cursorBlink = profile.appearance.cursor.blink;
    _copyOnSelect = profile.interaction.copyOnSelect;
    _altClickMovesCursor = profile.interaction.altClickMovesCursor;
    _optionDragMode = profile.interaction.optionDragMode;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _disposeControllers([
      _nameController,
      _tagsController,
      _triggersController,
      _switchRulesController,
      _shellController,
      _cwdController,
      _scrollbackController,
      _fontFamilyController,
      _fontSizeController,
      _lineHeightController,
      _sectionSearchController,
      ..._colorControllers.values,
    ]);
    _disposeControllers(_argControllers);
    _disposeControllers(_fallbackControllers);
    _disposeFocusNodes([
      _nameFocusNode,
      _tagsFocusNode,
      _triggersFocusNode,
      _switchRulesFocusNode,
      _shellFocusNode,
      _scrollbackFocusNode,
      _fontFamilyFocusNode,
      _fontSizeFocusNode,
      _lineHeightFocusNode,
      _sectionSearchFocusNode,
      ..._sectionNavFocusNodes.values,
      ..._colorFocusNodes.values,
    ]);
    for (final entry in _envControllers) {
      entry.dispose();
    }
    super.dispose();
  }

  void _disposeControllers(List<TextEditingController> controllers) {
    for (final controller in controllers) {
      controller.dispose();
    }
  }

  void _disposeFocusNodes(List<FocusNode> focusNodes) {
    for (final focusNode in focusNodes) {
      focusNode.dispose();
    }
  }

  TextEditingController _trackedController({String text = ''}) {
    final controller = TextEditingController(text: text);
    controller.addListener(_markDirtyFromListener);
    return controller;
  }

  _EnvEntryControllers _trackedEnvEntry({String key = '', String value = ''}) {
    return _EnvEntryControllers(
      keyController: _trackedController(text: key),
      valueController: _trackedController(text: value),
      keyFocusNode: FocusNode(debugLabel: 'profile-editor-env-key'),
    );
  }

  TextEditingController _colorControllerForSpec(_ColorFieldSpec spec) {
    return _colorControllers[spec.fieldKey]!;
  }

  FocusNode _colorFocusNodeForSpec(_ColorFieldSpec spec) {
    return _colorFocusNodes[spec.fieldKey]!;
  }

  String? _colorValueForSpec(
    TerminalColorPalette palette,
    _ColorFieldSpec spec,
  ) {
    return switch (spec.group) {
      'special' => switch (spec.slot) {
        'foreground' => palette.special.foreground,
        'background' => palette.special.background,
        'cursor' => palette.special.cursor,
        'selection' => palette.special.selection,
        'tab' => palette.special.tab,
        _ => null,
      },
      'normal' => _ansiColorValueForSlot(palette.normal, spec.slot),
      'bright' => _ansiColorValueForSlot(palette.bright, spec.slot),
      _ => null,
    };
  }

  String? _ansiColorValueForSlot(TerminalAnsiColors colors, String slot) {
    return switch (slot) {
      'black' => colors.black,
      'red' => colors.red,
      'green' => colors.green,
      'yellow' => colors.yellow,
      'blue' => colors.blue,
      'magenta' => colors.magenta,
      'cyan' => colors.cyan,
      'white' => colors.white,
      _ => null,
    };
  }

  void _markDirtyFromListener() {
    if (!mounted) {
      return;
    }
    setState(() {
      _didEdit = _hasAnyDirtySection();
    });
  }

  void _addArg([String initialValue = '']) {
    setState(() {
      _didEdit = true;
      _argControllers.add(_trackedController(text: initialValue));
    });
  }

  void _removeArg(int index) {
    setState(() {
      _didEdit = true;
      final controller = _argControllers.removeAt(index);
      controller.dispose();
    });
  }

  void _moveArg(int from, int to) {
    if (to < 0 || to >= _argControllers.length) {
      return;
    }
    setState(() {
      _didEdit = true;
      final controller = _argControllers.removeAt(from);
      _argControllers.insert(to, controller);
    });
  }

  void _addEnv({String key = '', String value = ''}) {
    setState(() {
      _didEdit = true;
      _envControllers.add(_trackedEnvEntry(key: key, value: value));
    });
  }

  void _removeEnv(int index) {
    setState(() {
      _didEdit = true;
      final entry = _envControllers.removeAt(index);
      entry.dispose();
    });
  }

  void _moveEnv(int from, int to) {
    if (to < 0 || to >= _envControllers.length) {
      return;
    }
    setState(() {
      _didEdit = true;
      final entry = _envControllers.removeAt(from);
      _envControllers.insert(to, entry);
    });
  }

  void _addFallback([String initialValue = '']) {
    setState(() {
      _didEdit = true;
      _fallbackControllers.add(_trackedController(text: initialValue));
    });
  }

  void _removeFallback(int index) {
    setState(() {
      _didEdit = true;
      final controller = _fallbackControllers.removeAt(index);
      controller.dispose();
    });
  }

  void _moveFallback(int from, int to) {
    if (to < 0 || to >= _fallbackControllers.length) {
      return;
    }
    setState(() {
      _didEdit = true;
      final controller = _fallbackControllers.removeAt(from);
      _fallbackControllers.insert(to, controller);
    });
  }

  String? _requiredFieldError(String value, String label) {
    if (value.trim().isEmpty) {
      return context.l10n.fieldIsRequired(label);
    }
    return null;
  }

  String? _positiveIntegerError(String value, String label, {int? maximum}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return context.l10n.fieldIsRequired(label);
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 1) {
      return context.l10n.fieldMustBePositiveInteger(label);
    }
    if (maximum != null && parsed > maximum) {
      return context.l10n.fieldMustBeAtMost(label, maximum);
    }
    return null;
  }

  String? _positiveDoubleError(String value, String label) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return context.l10n.fieldIsRequired(label);
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return context.l10n.fieldMustBeGreaterThanZero(label);
    }
    return null;
  }

  String? _envKeyError(int index) {
    if (index == 0) {
      final limitError = _envLimitError();
      if (limitError != null) {
        return limitError;
      }
    }
    final trimmed = _envControllers[index].keyController.text.trim();
    if (trimmed.isEmpty) {
      return context.l10n.environmentKeyRequired;
    }
    final duplicateCount = _envControllers
        .map((entry) => entry.keyController.text.trim())
        .where((key) => key == trimmed)
        .length;
    if (duplicateCount > 1) {
      return context.l10n.environmentKeyUnique;
    }
    return null;
  }

  bool get _hasColorErrors => _colorErrors.values.any((error) => error != null);

  String? _validateOptionalHexColor(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return isValidOptionalHexColor(trimmed)
        ? null
        : context.l10n.hexColorValidation;
  }

  void _handleColorChanged(String fieldKey, String value) {
    setState(() {
      if (_didAttemptSave || _colorErrors[fieldKey] != null) {
        _colorErrors[fieldKey] = _validateOptionalHexColor(value);
      }
    });
  }

  void _normalizeColorField(String fieldKey, TextEditingController controller) {
    final trimmed = controller.text.trim();
    String nextText = trimmed;
    String? nextError;
    var didChangeText = false;

    if (trimmed.isEmpty) {
      nextText = '';
      nextError = null;
    } else {
      try {
        nextText = normalizeHexColor(trimmed);
        nextError = null;
      } on FormatException {
        nextError = context.l10n.hexColorValidation;
      }
    }

    if (controller.text != nextText) {
      didChangeText = true;
      controller.value = controller.value.copyWith(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
        composing: TextRange.empty,
      );
    }

    if (_colorErrors[fieldKey] != nextError || didChangeText) {
      setState(() {
        _colorErrors[fieldKey] = nextError;
      });
    }
  }

  bool _validateAllColorFields() {
    for (final spec in _allColorFieldSpecs) {
      _normalizeColorField(spec.fieldKey, _colorControllerForSpec(spec));
    }
    return !_hasColorErrors;
  }

  TerminalThemePreset? get _selectedThemePreset {
    final colors = _paletteFromControllerValues();
    for (final preset in terminalThemePresets) {
      if (preset.matchesColors(colors)) {
        return preset;
      }
    }
    return null;
  }

  bool get _usesAppThemeColors => _allColorFieldSpecs.every(
    (spec) => _colorControllerForSpec(spec).text.trim().isEmpty,
  );

  String? _normalizedColorValueForPreset(String rawValue) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    try {
      return normalizeHexColor(trimmed);
    } on FormatException {
      return null;
    }
  }

  void _applyThemePreset(TerminalThemePreset preset) {
    _didEdit = true;
    for (final spec in _allColorFieldSpecs) {
      _setControllerText(
        _colorControllerForSpec(spec),
        _colorValueForSpec(preset.palette, spec) ?? '',
      );
    }

    setState(() {
      for (final spec in _allColorFieldSpecs) {
        _colorErrors[spec.fieldKey] = null;
      }
    });
  }

  void _followAppThemeColors() {
    _didEdit = true;
    for (final spec in _allColorFieldSpecs) {
      _setControllerText(_colorControllerForSpec(spec), '');
    }
    setState(() {
      for (final spec in _allColorFieldSpecs) {
        _colorErrors[spec.fieldKey] = null;
      }
    });
  }

  TerminalColorPalette _paletteFromControllerValues() {
    String? valueFor(_ColorFieldSpec spec) {
      return _normalizedColorValueForPreset(_colorControllerForSpec(spec).text);
    }

    return TerminalColorPalette(
      special: TerminalSpecialColors(
        foreground: valueFor(_specialColorFieldSpecs[0]),
        background: valueFor(_specialColorFieldSpecs[1]),
        cursor: valueFor(_specialColorFieldSpecs[2]),
        selection: valueFor(_specialColorFieldSpecs[3]),
        tab: valueFor(_specialColorFieldSpecs[4]),
      ),
      normal: TerminalAnsiColors(
        black: valueFor(_normalAnsiColorFieldSpecs[0]),
        red: valueFor(_normalAnsiColorFieldSpecs[1]),
        green: valueFor(_normalAnsiColorFieldSpecs[2]),
        yellow: valueFor(_normalAnsiColorFieldSpecs[3]),
        blue: valueFor(_normalAnsiColorFieldSpecs[4]),
        magenta: valueFor(_normalAnsiColorFieldSpecs[5]),
        cyan: valueFor(_normalAnsiColorFieldSpecs[6]),
        white: valueFor(_normalAnsiColorFieldSpecs[7]),
      ),
      bright: TerminalAnsiColors(
        black: valueFor(_brightAnsiColorFieldSpecs[0]),
        red: valueFor(_brightAnsiColorFieldSpecs[1]),
        green: valueFor(_brightAnsiColorFieldSpecs[2]),
        yellow: valueFor(_brightAnsiColorFieldSpecs[3]),
        blue: valueFor(_brightAnsiColorFieldSpecs[4]),
        magenta: valueFor(_brightAnsiColorFieldSpecs[5]),
        cyan: valueFor(_brightAnsiColorFieldSpecs[6]),
        white: valueFor(_brightAnsiColorFieldSpecs[7]),
      ),
    );
  }

  void _setControllerText(TextEditingController controller, String value) {
    if (controller.text == value) {
      return;
    }
    controller.value = controller.value.copyWith(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
      composing: TextRange.empty,
    );
  }

  void _resetColorField(String fieldKey, TextEditingController controller) {
    controller.clear();
    setState(() {
      _colorErrors[fieldKey] = null;
    });
  }

  void _applyPickedColor(
    String fieldKey,
    TextEditingController controller,
    String? value,
  ) {
    controller.text = value ?? '';
    _normalizeColorField(fieldKey, controller);
  }

  List<String> _nonEmptyEntries(List<TextEditingController> controllers) {
    return [
      for (final controller in controllers)
        if (controller.text.trim().isNotEmpty) controller.text,
    ];
  }

  String? _tagsError(String text) {
    if (_normalizedTagsFromText(text).length > maxTerminalProfileTags) {
      return context.l10n.profileTagLimit(maxTerminalProfileTags);
    }
    return null;
  }

  String? _stringListLimitError({
    required List<TextEditingController> controllers,
    required int maxEntries,
    required String entryLabel,
  }) {
    return _nonEmptyEntries(controllers).length > maxEntries
        ? (entryLabel == 'arguments'
              ? context.l10n.profileArgumentLimit(maxEntries)
              : context.l10n.profileFallbackLimit(maxEntries))
        : null;
  }

  Map<String, String> _envEntries() {
    final env = <String, String>{};
    for (final entry in _envControllers) {
      final key = entry.keyController.text.trim();
      if (key.isEmpty) {
        continue;
      }
      env[key] = entry.valueController.text;
    }
    return env;
  }

  String? _envLimitError() {
    return _envEntries().length > maxTerminalEnvironmentEntries
        ? context.l10n.profileEnvironmentLimit(maxTerminalEnvironmentEntries)
        : null;
  }

  Future<void> _save() async {
    setState(() {
      _didAttemptSave = true;
    });
    final colorsValid = _validateAllColorFields();
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!colorsValid || !formValid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_focusFirstInvalidField());
        }
      });
      return;
    }

    final updated = widget.initialValue.copyWith(
      name: _nameController.text.trim(),
      tags: _normalizedTagsFromText(_tagsController.text),
      triggers: _triggersFromText(_triggersController.text),
      switchRules: _switchRulesFromText(_switchRulesController.text),
      shell: _shellController.text.trim(),
      args: _nonEmptyEntries(_argControllers),
      env: _envEntries(),
      cwd: _cwdController.text.trim().isEmpty
          ? null
          : _cwdController.text.trim(),
      sessionConfig: widget.initialValue.sessionConfig.copyWith(
        shellIntegration: widget.initialValue.sessionConfig.shellIntegration
            .copyWith(enabled: _shellIntegrationEnabled),
      ),
      terminalEmulation: _terminalEmulation,
      scrollbackLines: int.parse(_scrollbackController.text.trim()),
      appearance: widget.initialValue.appearance.copyWith(
        font: widget.initialValue.appearance.font.copyWith(
          family: _fontFamilyController.text.trim(),
          fallback: _nonEmptyEntries(
            _fallbackControllers,
          ).map((value) => value.trim()).toList(),
          size: double.parse(_fontSizeController.text.trim()),
          lineHeight: double.parse(_lineHeightController.text.trim()),
        ),
        colors: TerminalColorPalette(
          special: TerminalSpecialColors(
            foreground: _normalizedColorValueForPreset(
              _colorControllerForSpec(_specialColorFieldSpecs[0]).text,
            ),
            background: _normalizedColorValueForPreset(
              _colorControllerForSpec(_specialColorFieldSpecs[1]).text,
            ),
            cursor: _normalizedColorValueForPreset(
              _colorControllerForSpec(_specialColorFieldSpecs[2]).text,
            ),
            selection: _normalizedColorValueForPreset(
              _colorControllerForSpec(_specialColorFieldSpecs[3]).text,
            ),
            tab: _normalizedColorValueForPreset(
              _colorControllerForSpec(_specialColorFieldSpecs[4]).text,
            ),
          ),
          normal: TerminalAnsiColors(
            black: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[0]).text,
            ),
            red: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[1]).text,
            ),
            green: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[2]).text,
            ),
            yellow: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[3]).text,
            ),
            blue: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[4]).text,
            ),
            magenta: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[5]).text,
            ),
            cyan: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[6]).text,
            ),
            white: _normalizedColorValueForPreset(
              _colorControllerForSpec(_normalAnsiColorFieldSpecs[7]).text,
            ),
          ),
          bright: TerminalAnsiColors(
            black: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[0]).text,
            ),
            red: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[1]).text,
            ),
            green: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[2]).text,
            ),
            yellow: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[3]).text,
            ),
            blue: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[4]).text,
            ),
            magenta: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[5]).text,
            ),
            cyan: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[6]).text,
            ),
            white: _normalizedColorValueForPreset(
              _colorControllerForSpec(_brightAnsiColorFieldSpecs[7]).text,
            ),
          ),
        ),
        cursor: widget.initialValue.appearance.cursor.copyWith(
          shape: _cursorShape,
          blink: _cursorBlink,
        ),
      ),
      interaction: widget.initialValue.interaction.copyWith(
        copyOnSelect: _copyOnSelect,
        altClickMovesCursor: _altClickMovesCursor,
        optionDragMode: _optionDragMode,
      ),
    );
    await _closeWithResult(updated);
  }

  Future<void> _closeWithResult(TerminalProfile? result) async {
    final shouldClose = await _confirmDiscardIfNeeded(
      ignoreDirtyState: result != null,
    );
    if (!shouldClose || !mounted) {
      return;
    }
    setState(() {
      _allowClose = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pop(result);
      }
    });
  }

  Future<bool> _confirmDiscardIfNeeded({bool ignoreDirtyState = false}) async {
    if (_allowClose || ignoreDirtyState || !_didEdit) {
      return true;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialogScaffold(
        key: const Key('profile-editor-discard-dialog'),
        title: dialogContext.l10n.discardChangesQuestion,
        subtitle: dialogContext.l10n.discardProfileChangesWarning,
        body: const SizedBox.shrink(),
        footer: Wrap(
          spacing: dialogContext.appTheme.spacing.sm,
          runSpacing: dialogContext.appTheme.spacing.sm,
          alignment: WrapAlignment.end,
          children: [
            AppActionButton(
              buttonKey: const Key('profile-editor-discard-cancel'),
              tone: AppActionTone.secondary,
              label: dialogContext.l10n.keepEditing,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            AppActionButton(
              buttonKey: const Key('profile-editor-discard-confirm'),
              tone: AppActionTone.danger,
              icon: Icons.delete_outline,
              label: dialogContext.l10n.discardChanges,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        ),
      ),
    );
    return discard ?? false;
  }

  Future<void> _focusFirstInvalidField() async {
    final focusNode = _firstInvalidFocusNode();
    final fallbackFontsInvalid =
        _stringListLimitError(
          controllers: _fallbackControllers,
          maxEntries: maxTerminalFontFallbackFamilies,
          entryLabel: 'fallback fonts',
        ) !=
        null;
    final customColorsInvalid = _allColorFieldSpecs.any(
      (spec) =>
          _validateOptionalHexColor(_colorControllerForSpec(spec).text) != null,
    );
    if ((fallbackFontsInvalid && !_fallbackFontsExpanded) ||
        (customColorsInvalid && !_customColorsExpanded)) {
      setState(() {
        if (fallbackFontsInvalid) _fallbackFontsExpanded = true;
        if (customColorsInvalid) _customColorsExpanded = true;
      });
      await WidgetsBinding.instance.endOfFrame;
    }
    final section = focusNode == null
        ? _firstInvalidSection()
        : _sectionForFocusNode(focusNode);
    if (section != null && _activeSection != section) {
      setState(() {
        _activeSection = section;
      });
      await WidgetsBinding.instance.endOfFrame;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
    if (focusNode == null) {
      return;
    }
    focusNode.requestFocus();
    final context = focusNode.context;
    if (context != null && context.mounted) {
      await Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: 0.2,
      );
    }
  }

  _ProfileEditorSection? _sectionForFocusNode(FocusNode focusNode) {
    if (identical(focusNode, _nameFocusNode) ||
        identical(focusNode, _tagsFocusNode)) {
      return _ProfileEditorSection.general;
    }
    if (identical(focusNode, _shellFocusNode) ||
        _envControllers.any(
          (entry) => identical(focusNode, entry.keyFocusNode),
        )) {
      return _ProfileEditorSection.startup;
    }
    if (identical(focusNode, _scrollbackFocusNode)) {
      return _ProfileEditorSection.terminal;
    }
    if (identical(focusNode, _fontFamilyFocusNode) ||
        identical(focusNode, _fontSizeFocusNode) ||
        identical(focusNode, _lineHeightFocusNode) ||
        _colorFocusNodes.values.any((node) => identical(node, focusNode))) {
      return _ProfileEditorSection.appearance;
    }
    if (identical(focusNode, _triggersFocusNode) ||
        identical(focusNode, _switchRulesFocusNode)) {
      return _ProfileEditorSection.automation;
    }
    return null;
  }

  _ProfileEditorSection? _firstInvalidSection() {
    if (_requiredFieldError(_nameController.text, 'Name') != null ||
        _tagsError(_tagsController.text) != null) {
      return _ProfileEditorSection.general;
    }
    if (_requiredFieldError(_shellController.text, 'Shell') != null ||
        _stringListLimitError(
              controllers: _argControllers,
              maxEntries: maxTerminalLaunchArgs,
              entryLabel: 'arguments',
            ) !=
            null ||
        _envLimitError() != null ||
        _envControllers.indexed.any(
          (entry) => _envKeyError(entry.$1) != null,
        )) {
      return _ProfileEditorSection.startup;
    }
    if (_positiveIntegerError(
          _scrollbackController.text,
          'Scrollback lines',
          maximum: maxTerminalScrollbackLines,
        ) !=
        null) {
      return _ProfileEditorSection.terminal;
    }
    if (_requiredFieldError(_fontFamilyController.text, 'Font family') !=
            null ||
        _stringListLimitError(
              controllers: _fallbackControllers,
              maxEntries: maxTerminalFontFallbackFamilies,
              entryLabel: 'fallback fonts',
            ) !=
            null ||
        _positiveDoubleError(_fontSizeController.text, 'Font size') != null ||
        _positiveDoubleError(_lineHeightController.text, 'Line height') !=
            null ||
        _allColorFieldSpecs.any(
          (spec) =>
              _validateOptionalHexColor(_colorControllerForSpec(spec).text) !=
              null,
        )) {
      return _ProfileEditorSection.appearance;
    }
    if (_triggerLinesError(_triggersController.text) != null ||
        _switchRuleLinesError(_switchRulesController.text) != null) {
      return _ProfileEditorSection.automation;
    }
    return null;
  }

  FocusNode? _firstInvalidFocusNode() {
    if (_requiredFieldError(_nameController.text, 'Name') != null) {
      return _nameFocusNode;
    }
    if (_tagsError(_tagsController.text) != null) {
      return _tagsFocusNode;
    }
    if (_requiredFieldError(_shellController.text, 'Shell') != null) {
      return _shellFocusNode;
    }
    if (_stringListLimitError(
          controllers: _argControllers,
          maxEntries: maxTerminalLaunchArgs,
          entryLabel: 'arguments',
        ) !=
        null) {
      return null;
    }
    if (_triggerLinesError(_triggersController.text) != null) {
      return _triggersFocusNode;
    }
    if (_switchRuleLinesError(_switchRulesController.text) != null) {
      return _switchRulesFocusNode;
    }
    for (final entry in _envControllers) {
      if (_envKeyError(_envControllers.indexOf(entry)) != null) {
        return entry.keyFocusNode;
      }
    }
    if (_positiveIntegerError(
          _scrollbackController.text,
          'Scrollback lines',
          maximum: maxTerminalScrollbackLines,
        ) !=
        null) {
      return _scrollbackFocusNode;
    }
    if (_requiredFieldError(_fontFamilyController.text, 'Font family') !=
        null) {
      return _fontFamilyFocusNode;
    }
    if (_stringListLimitError(
          controllers: _fallbackControllers,
          maxEntries: maxTerminalFontFallbackFamilies,
          entryLabel: 'fallback fonts',
        ) !=
        null) {
      return null;
    }
    if (_positiveDoubleError(_fontSizeController.text, 'Font size') != null) {
      return _fontSizeFocusNode;
    }
    if (_positiveDoubleError(_lineHeightController.text, 'Line height') !=
        null) {
      return _lineHeightFocusNode;
    }
    for (final spec in _allColorFieldSpecs) {
      if (_validateOptionalHexColor(_colorControllerForSpec(spec).text) !=
          null) {
        return _colorFocusNodeForSpec(spec);
      }
    }
    return null;
  }

  Future<void> _jumpToSection(_ProfileEditorSection section) async {
    setState(() {
      _activeSection = section;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (_scrollController.hasClients) {
      await _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<_ProfileEditorSectionSpec> _matchingSectionSpecs() {
    final normalizedTerms = _sectionSearchQuery
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .toList(growable: false);
    if (normalizedTerms.isEmpty) {
      return _profileEditorSections;
    }
    return _profileEditorSections
        .where((spec) {
          final searchable = <String>[
            spec.label,
            context.l10n.profileSectionName(spec.section.name),
            ...spec.searchTerms,
          ].join('\n').toLowerCase();
          return normalizedTerms.every(searchable.contains);
        })
        .toList(growable: false);
  }

  void _updateSectionSearch(String value) {
    setState(() {
      _sectionSearchQuery = value;
      final matchingSections = _matchingSectionSpecs();
      if (matchingSections.isNotEmpty &&
          !matchingSections.any((spec) => spec.section == _activeSection)) {
        _activeSection = matchingSections.first.section;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  bool _stringListsEqual(List<String> left, List<String> right) {
    if (left.length != right.length) {
      return false;
    }
    for (var index = 0; index < left.length; index += 1) {
      if (left[index] != right[index]) {
        return false;
      }
    }
    return true;
  }

  List<String> _controllerTexts(List<TextEditingController> controllers) {
    return [for (final controller in controllers) controller.text];
  }

  List<String> _initialEnvLines() {
    return [
      for (final entry in widget.initialValue.launch.env.entries)
        '${entry.key}=${entry.value}',
    ];
  }

  List<String> _currentEnvLines() {
    return [
      for (final entry in _envControllers)
        '${entry.keyController.text}=${entry.valueController.text}',
    ];
  }

  bool _isSectionDirty(_ProfileEditorSection section) {
    final profile = widget.initialValue;
    return switch (section) {
      _ProfileEditorSection.general =>
        _nameController.text != profile.name ||
            !_stringListsEqual(
              _normalizedTagsFromText(_tagsController.text),
              profile.tags,
            ),
      _ProfileEditorSection.startup =>
        _shellController.text != profile.shell ||
            _cwdController.text != (profile.cwd ?? '') ||
            !_stringListsEqual(
              _controllerTexts(_argControllers),
              profile.args,
            ) ||
            !_stringListsEqual(_currentEnvLines(), _initialEnvLines()),
      _ProfileEditorSection.terminal =>
        _terminalEmulation != profile.terminalEmulation ||
            _scrollbackController.text != profile.scrollbackLines.toString(),
      _ProfileEditorSection.appearance =>
        _fontFamilyController.text != profile.appearance.font.family ||
            !_stringListsEqual(
              _controllerTexts(_fallbackControllers),
              profile.appearance.font.fallback,
            ) ||
            _fontSizeController.text !=
                profile.appearance.font.size.toString() ||
            _lineHeightController.text !=
                profile.appearance.font.lineHeight.toString() ||
            _cursorShape != profile.appearance.cursor.shape ||
            _cursorBlink != profile.appearance.cursor.blink ||
            _allColorFieldSpecs.any(
              (spec) =>
                  _colorControllerForSpec(spec).text !=
                  (_colorValueForSpec(profile.appearance.colors, spec) ?? ''),
            ),
      _ProfileEditorSection.keys =>
        _copyOnSelect != profile.interaction.copyOnSelect ||
            _altClickMovesCursor != profile.interaction.altClickMovesCursor ||
            _optionDragMode != profile.interaction.optionDragMode,
      _ProfileEditorSection.automation =>
        _triggersController.text !=
                profile.triggers.map(_triggerLineFor).join('\n') ||
            _switchRulesController.text !=
                profile.switchRules.map(_switchRuleLineFor).join('\n'),
      _ProfileEditorSection.advanced =>
        _shellIntegrationEnabled !=
            profile.sessionConfig.shellIntegration.enabled,
    };
  }

  bool _hasAnyDirtySection() {
    return _profileEditorSections.any((spec) => _isSectionDirty(spec.section));
  }

  int _dirtySectionCount() {
    return _profileEditorSections
        .where((spec) => _isSectionDirty(spec.section))
        .length;
  }

  void _replaceStringListControllers(
    List<TextEditingController> controllers,
    Iterable<String> values,
  ) {
    _disposeControllers(controllers);
    controllers
      ..clear()
      ..addAll(values.map((value) => _trackedController(text: value)));
  }

  void _replaceEnvControllers(Map<String, String> values) {
    for (final entry in _envControllers) {
      entry.dispose();
    }
    _envControllers
      ..clear()
      ..addAll(
        values.entries.map(
          (entry) => _trackedEnvEntry(key: entry.key, value: entry.value),
        ),
      );
  }

  void _resetSection(_ProfileEditorSection section) {
    final profile = widget.initialValue;
    switch (section) {
      case _ProfileEditorSection.general:
        _setControllerText(_nameController, profile.name);
        _setControllerText(_tagsController, profile.tags.join(', '));
      case _ProfileEditorSection.startup:
        _setControllerText(_shellController, profile.shell);
        _setControllerText(_cwdController, profile.cwd ?? '');
        _replaceStringListControllers(_argControllers, profile.args);
        _replaceEnvControllers(profile.launch.env);
      case _ProfileEditorSection.terminal:
        _terminalEmulation = profile.terminalEmulation;
        _setControllerText(
          _scrollbackController,
          profile.scrollbackLines.toString(),
        );
      case _ProfileEditorSection.appearance:
        _setControllerText(
          _fontFamilyController,
          profile.appearance.font.family,
        );
        _replaceStringListControllers(
          _fallbackControllers,
          profile.appearance.font.fallback,
        );
        _setControllerText(
          _fontSizeController,
          profile.appearance.font.size.toString(),
        );
        _setControllerText(
          _lineHeightController,
          profile.appearance.font.lineHeight.toString(),
        );
        for (final spec in _allColorFieldSpecs) {
          _setControllerText(
            _colorControllerForSpec(spec),
            _colorValueForSpec(profile.appearance.colors, spec) ?? '',
          );
          _colorErrors[spec.fieldKey] = null;
        }
        _cursorShape = profile.appearance.cursor.shape;
        _cursorBlink = profile.appearance.cursor.blink;
      case _ProfileEditorSection.keys:
        _copyOnSelect = profile.interaction.copyOnSelect;
        _altClickMovesCursor = profile.interaction.altClickMovesCursor;
        _optionDragMode = profile.interaction.optionDragMode;
      case _ProfileEditorSection.automation:
        _setControllerText(
          _triggersController,
          profile.triggers.map(_triggerLineFor).join('\n'),
        );
        _setControllerText(
          _switchRulesController,
          profile.switchRules.map(_switchRuleLineFor).join('\n'),
        );
      case _ProfileEditorSection.advanced:
        _shellIntegrationEnabled =
            profile.sessionConfig.shellIntegration.enabled;
    }

    setState(() {
      _didEdit = _hasAnyDirtySection();
    });
  }

  Widget _buildSectionNavigation(
    BuildContext context, {
    required bool vertical,
    bool compact = false,
  }) {
    final theme = context.appTheme;
    final matchingSections = _matchingSectionSpecs();
    final dirtySectionCount = _dirtySectionCount();
    final compactControlHeight = math.max(
      32.0,
      MediaQuery.textScalerOf(context).scale(16) * 1.5 + 8,
    );
    final children = [
      for (final (index, spec) in matchingSections.indexed)
        _ProfileEditorSectionNavItem(
          key: Key('profile-editor-nav-${spec.section.name}'),
          spec: spec,
          selected: _activeSection == spec.section,
          dirty: _isSectionDirty(spec.section),
          vertical: vertical,
          focusNode: _sectionNavFocusNodes[spec.section],
          focusOrder: 20 + index.toDouble(),
          onReset: () => _resetSection(spec.section),
          onTap: () => unawaited(_jumpToSection(spec.section)),
        ),
    ];
    final searchHasQuery = _sectionSearchQuery.trim().isNotEmpty;
    final searchField = FocusTraversalOrder(
      order: const NumericFocusOrder(10),
      child: Semantics(
        identifier: 'profile-editor-section-search',
        label: context.l10n.findProfileSetting,
        container: true,
        explicitChildNodes: true,
        child: TextField(
          key: const Key('profile-editor-section-search'),
          controller: _sectionSearchController,
          focusNode: _sectionSearchFocusNode,
          onChanged: _updateSectionSearch,
          textInputAction: TextInputAction.search,
          textAlignVertical: compact ? TextAlignVertical.center : null,
          decoration: InputDecoration(
            visualDensity: compact ? VisualDensity.standard : null,
            constraints: compact
                ? BoxConstraints.tightFor(height: compactControlHeight)
                : null,
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 10)
                : null,
            prefixIconConstraints: compact
                ? const BoxConstraints(minWidth: 32, minHeight: 32)
                : null,
            hintText: context.l10n.findSetting,
            prefixIcon: const Icon(AppIcons.search, size: 18),
            suffixIcon: searchHasQuery
                ? IconButton(
                    key: const Key('profile-editor-section-search-clear'),
                    tooltip: context.l10n.clearSettingsSearch,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _sectionSearchController.clear();
                      _updateSectionSearch('');
                    },
                  )
                : null,
            isDense: true,
          ),
        ),
      ),
    );
    final matchedFields = matchingSections
        .expand((spec) => spec.searchTerms)
        .expand(
          (term) => RegExp(r'[\u3400-\u9fff]').hasMatch(term)
              ? term.split(' ')
              : [term],
        )
        .where(
          (field) => field.toLowerCase().contains(
            _sectionSearchQuery.trim().toLowerCase(),
          ),
        )
        .toSet()
        .take(3)
        .join(' · ');
    final resultSummary = searchHasQuery
        ? Padding(
            padding: EdgeInsets.only(top: theme.spacing.xs),
            child: Wrap(
              spacing: 6,
              children: [
                Text(
                  matchingSections.isEmpty
                      ? context.l10n.noSettingsFound
                      : context.l10n.sectionsFound(matchingSections.length),
                  key: const Key('profile-editor-section-search-count'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: matchingSections.isEmpty
                        ? theme.warning
                        : theme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (matchedFields.isNotEmpty)
                  Text(
                    matchedFields,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          )
        : const SizedBox.shrink();
    final dirtySummary = dirtySectionCount > 0
        ? Padding(
            padding: EdgeInsets.only(top: theme.spacing.xs),
            child: Text(
              context.l10n.modifiedSections(dirtySectionCount),
              key: const Key('profile-editor-dirty-summary'),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: theme.warning,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        : const SizedBox.shrink();
    final emptyState = matchingSections.isEmpty
        ? Padding(
            padding: EdgeInsets.only(top: theme.spacing.sm),
            child: Text(
              context.l10n.noProfileSettingsMatch(_sectionSearchQuery.trim()),
              key: const Key('profile-editor-section-search-empty'),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: theme.textMuted),
            ),
          )
        : const SizedBox.shrink();

    if (compact && !vertical) {
      return Column(
        key: const Key('profile-editor-section-nav'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: searchField),
              SizedBox(width: theme.spacing.sm),
              SizedBox(
                width: 156,
                child: AppDropdownFormField<_ProfileEditorSection>(
                  key: ValueKey(
                    'profile-editor-compact-nav-$_activeSection-$_sectionSearchQuery',
                  ),
                  initialValue:
                      matchingSections.any((s) => s.section == _activeSection)
                      ? _activeSection
                      : null,
                  isExpanded: true,
                  iconSize: 18,
                  fieldHeight: compactControlHeight,
                  decoration: InputDecoration(
                    isDense: true,
                    isCollapsed: true,
                    visualDensity: VisualDensity.standard,
                    constraints: BoxConstraints.tightFor(
                      height: compactControlHeight,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    hintText: context.l10n.profileEditorSectionNavigation,
                  ),
                  items: [
                    for (final spec in matchingSections)
                      DropdownMenuItem(
                        value: spec.section,
                        child: Text(
                          context.l10n.profileSectionName(spec.section.name),
                        ),
                      ),
                  ],
                  onChanged: (section) {
                    if (section != null) unawaited(_jumpToSection(section));
                  },
                ),
              ),
              if (_isSectionDirty(_activeSection))
                Overlay.wrap(
                  alwaysSizeToContent: true,
                  clipBehavior: Clip.none,
                  child: IconButton(
                    tooltip: context.l10n.resetProfileSection(
                      context.l10n.profileSectionName(_activeSection.name),
                    ),
                    onPressed: () => _resetSection(_activeSection),
                    icon: Icon(
                      Icons.restart_alt,
                      size: 18,
                      semanticLabel: context.l10n.resetProfileSection(
                        context.l10n.profileSectionName(_activeSection.name),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          resultSummary,
          emptyState,
        ],
      );
    }

    if (!vertical) {
      return Semantics(
        identifier: 'profile-editor-section-nav',
        label: context.l10n.profileEditorSectionNavigation,
        container: true,
        explicitChildNodes: true,
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: AppPanel(
            key: const Key('profile-editor-section-nav'),
            tone: context.usesMobileNavigation
                ? AppPanelTone.panel
                : AppPanelTone.chrome,
            padding: EdgeInsets.all(
              context.usesMobileNavigation ? 0 : theme.spacing.sm,
            ),
            border: context.usesMobileNavigation ? const Border() : null,
            borderRadius: BorderRadius.circular(theme.radius.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                searchField,
                resultSummary,
                dirtySummary,
                if (matchingSections.isNotEmpty) ...[
                  SizedBox(height: theme.spacing.sm),
                  AppScrollEdgeFade(
                    child: SingleChildScrollView(
                      key: const Key('profile-editor-section-nav-scroll'),
                      scrollDirection: Axis.horizontal,
                      child: Row(children: children),
                    ),
                  ),
                ] else
                  emptyState,
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      identifier: 'profile-editor-section-nav',
      label: context.l10n.profileEditorSectionNavigation,
      container: true,
      explicitChildNodes: true,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: KeyedSubtree(
          key: const Key('profile-editor-section-nav'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchField,
              resultSummary,
              dirtySummary,
              SizedBox(height: theme.spacing.xl),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: matchingSections.isNotEmpty
                        ? children
                        : [emptyState],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildThemedDialog(context);
  }

  Widget _buildThemedDialog(BuildContext context) {
    final theme = context.appTheme;
    final screenSize = MediaQuery.sizeOf(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final mobile =
        context.usesTouchControlDensity && screenSize.shortestSide < 600;
    final compact = !mobile && screenSize.height - keyboardInset < 560;
    final pageInset = mobile || compact ? theme.spacing.lg : theme.spacing.xxl;
    final dialogWidth = mobile
        ? screenSize.width
        : math.min(screenSize.width - 32, 940.0);
    final dialogHeight = mobile
        ? screenSize.height - keyboardInset
        : math.max(
            0.0,
            math.min(
              screenSize.height - keyboardInset - 32,
              _activeSection == _ProfileEditorSection.general ? 560.0 : 700.0,
            ),
          );

    return PopScope<TerminalProfile?>(
      canPop: _allowClose || !_didEdit,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _allowClose) {
          return;
        }
        unawaited(_closeWithResult(null));
      },
      child: Semantics(
        identifier: 'profile-editor-dialog',
        label: context.l10n.profileEditorDialog,
        container: true,
        explicitChildNodes: true,
        child: AppDialogScaffold(
          key: const Key('profile-editor-dialog'),
          title: compact && _nameController.text.trim().isNotEmpty
              ? _nameController.text.trim()
              : widget.title ?? context.l10n.editProfile,
          titleMaxLines: compact ? 1 : null,
          actions: [
            if (compact && _dirtySectionCount() > 0)
              Text(
                context.l10n.modifiedSections(_dirtySectionCount()),
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: theme.textMuted),
              ),
          ],
          subtitle: mobile || compact || _nameController.text.trim().isEmpty
              ? null
              : _nameController.text.trim(),
          onClose: () => unawaited(_closeWithResult(null)),
          closeTooltip: context.l10n.closeProfileEditor,
          insetPadding: EdgeInsets.all(mobile ? 0 : theme.spacing.md),
          centerInViewport: !mobile,
          borderRadius: mobile ? BorderRadius.zero : null,
          constraints: const BoxConstraints(maxWidth: 940),
          width: dialogWidth,
          height: dialogHeight,
          expandBody: true,
          titleTextStyle: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: theme.textPrimary),
          subtitleTextStyle: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: theme.textSubtle),
          headerPadding: EdgeInsets.only(
            left: pageInset,
            top: compact ? theme.spacing.sm : theme.spacing.lg,
            right: pageInset,
            bottom: compact ? theme.spacing.sm : theme.spacing.lg,
          ),
          bodyPadding: EdgeInsets.zero,
          footerPadding: EdgeInsets.symmetric(
            horizontal: pageInset,
            vertical: compact ? theme.spacing.sm : theme.spacing.lg,
          ),
          body: Form(
            key: _formKey,
            autovalidateMode: _didAttemptSave
                ? AutovalidateMode.always
                : AutovalidateMode.disabled,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showSideNavigation = constraints.maxWidth >= 680;
                const sideNavigationWidth = 210.0;
                final sectionNavigation = _buildSectionNavigation(
                  context,
                  vertical: showSideNavigation,
                  compact: compact,
                );
                final scrollableSections = Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: !mobile,
                  trackVisibility: !mobile,
                  interactive: true,
                  radius: Radius.circular(theme.radius.sm),
                  thickness: theme.spacing.sm,
                  child: SingleChildScrollView(
                    key: const Key('profile-editor-scroll-view'),
                    controller: _scrollController,
                    padding: EdgeInsets.only(
                      left: pageInset,
                      top: mobile ? theme.spacing.xl : theme.spacing.xxl,
                      right: pageInset,
                      bottom: mobile ? theme.spacing.xl : theme.spacing.xxl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Offstage(
                          offstage:
                              _activeSection != _ProfileEditorSection.general,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-general'),
                            child: KeyedSubtree(
                              key: const Key('profile-editor-section-identity'),
                              child: SettingsSection(
                                anchorKey: _generalSectionKey,
                                title: context.l10n.general,
                                description:
                                    context.l10n.generalProfileDescription,
                                children: [
                                  _ProfileFormGroup(
                                    children: [
                                      _ProfileLabeledControl(
                                        label: context.l10n.name,
                                        child: TextFormField(
                                          key: const Key('profile-editor-name'),
                                          controller: _nameController,
                                          focusNode: _nameFocusNode,
                                          decoration: _profileFieldDecoration(),
                                          validator: (value) =>
                                              _requiredFieldError(
                                                value ?? '',
                                                context.l10n.name,
                                              ),
                                        ),
                                      ),
                                      SizedBox(
                                        height: context.usesMobileNavigation
                                            ? theme.spacing.xl
                                            : theme.spacing.xxl,
                                      ),
                                      _ProfileLabeledControl(
                                        label: context.l10n.tags,
                                        helperText: context.l10n.tagsCommaHelp,
                                        child: TextFormField(
                                          key: const Key('profile-editor-tags'),
                                          controller: _tagsController,
                                          focusNode: _tagsFocusNode,
                                          decoration: _profileFieldDecoration(
                                            hintText:
                                                context.l10n.tagsCommaHelp,
                                          ),
                                          validator: (value) =>
                                              _tagsError(value ?? ''),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Offstage(
                          offstage:
                              _activeSection != _ProfileEditorSection.startup,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-startup'),
                            child: SettingsSection(
                              anchorKey: _startupSectionKey,
                              title: context.l10n.startup,
                              description:
                                  context.l10n.profileStartupDescription,
                              children: [
                                _ProfileFormGroup(
                                  key: const Key(
                                    'profile-editor-group-command',
                                  ),
                                  title: context.l10n.command,
                                  children: [
                                    _ProfileLabeledControl(
                                      label: context.l10n.shellProgram,
                                      child: TextFormField(
                                        key: const Key('profile-editor-shell'),
                                        controller: _shellController,
                                        focusNode: _shellFocusNode,
                                        decoration: _profileFieldDecoration(),
                                        validator: (value) =>
                                            _requiredFieldError(
                                              value ?? '',
                                              context.l10n.shell,
                                            ),
                                      ),
                                    ),
                                    SizedBox(
                                      height: context.usesMobileNavigation
                                          ? theme.spacing.xl
                                          : theme.spacing.xxl,
                                    ),
                                    _ProfileLabeledControl(
                                      label: context.l10n.workingDirectory,
                                      helperText:
                                          context.l10n.workingDirectoryHelp,
                                      child: TextFormField(
                                        key: const Key('profile-editor-cwd'),
                                        controller: _cwdController,
                                        decoration: _profileFieldDecoration(),
                                      ),
                                    ),
                                  ],
                                ),
                                _ProfileFormGroup(
                                  key: const Key(
                                    'profile-editor-group-launch-data',
                                  ),
                                  title: context.l10n.argumentsAndEnvironment,
                                  children: [
                                    _buildStringListEditor(
                                      context,
                                      title: context.l10n.arguments,
                                      addKey: const Key(
                                        'profile-editor-add-arg',
                                      ),
                                      addLabel: context.l10n.addArgument,
                                      emptyLabel:
                                          context.l10n.noLaunchArguments,
                                      controllers: _argControllers,
                                      fieldKeyPrefix: 'profile-editor-arg',
                                      compactRows: true,
                                      maxEntries: maxTerminalLaunchArgs,
                                      limitEntryLabel: 'arguments',
                                      onAdd: _addArg,
                                      onRemove: _removeArg,
                                      onMoveUp: (index) =>
                                          _moveArg(index, index - 1),
                                      onMoveDown: (index) =>
                                          _moveArg(index, index + 1),
                                    ),
                                    SizedBox(
                                      height: context.usesMobileNavigation
                                          ? theme.spacing.xl
                                          : theme.spacing.xxl,
                                    ),
                                    _buildEnvEditor(context),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        Offstage(
                          offstage:
                              _activeSection != _ProfileEditorSection.terminal,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-terminal'),
                            child: KeyedSubtree(
                              key: const Key('profile-editor-section-session'),
                              child: SettingsSection(
                                anchorKey: _terminalSectionKey,
                                title: context.l10n.terminal,
                                description:
                                    context.l10n.terminalProfileDescription,
                                children: [
                                  _ProfileFormGroup(
                                    key: const Key(
                                      'profile-editor-group-terminal',
                                    ),
                                    children: [
                                      _ProfileSettingsGridRow(
                                        label: context.l10n.emulation,
                                        helperText:
                                            context.l10n.terminalEmulationHelp,
                                        child:
                                            AppDropdownFormField<
                                              TerminalEmulation
                                            >(
                                              key: const Key(
                                                'profile-editor-emulation',
                                              ),
                                              initialValue: _terminalEmulation,
                                              isExpanded: true,
                                              iconSize: 18,
                                              menuMaxHeight: 240,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    theme.radius.md,
                                                  ),
                                              decoration:
                                                  _profileFieldDecoration(),
                                              items: TerminalEmulation.values
                                                  .map(
                                                    (value) =>
                                                        DropdownMenuItem<
                                                          TerminalEmulation
                                                        >(
                                                          value: value,
                                                          child: Text(
                                                            terminalEmulationLabel(
                                                              value,
                                                            ),
                                                          ),
                                                        ),
                                                  )
                                                  .toList(),
                                              onChanged: (value) {
                                                if (value == null) {
                                                  return;
                                                }
                                                setState(() {
                                                  _didEdit = true;
                                                  _terminalEmulation = value;
                                                });
                                              },
                                            ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: theme.spacing.xl,
                                        ),
                                        child: Divider(
                                          height: 1,
                                          color: theme.border,
                                        ),
                                      ),
                                      _ProfileSettingsGridRow(
                                        label: context.l10n.scrollbackLines,
                                        helperText:
                                            context.l10n.scrollbackLinesHelp,
                                        trailingText: context.l10n.linesUnit,
                                        child: TextFormField(
                                          key: const Key(
                                            'profile-editor-scrollback',
                                          ),
                                          controller: _scrollbackController,
                                          focusNode: _scrollbackFocusNode,
                                          decoration: _profileFieldDecoration(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          validator: (value) =>
                                              _positiveIntegerError(
                                                value ?? '',
                                                context.l10n.scrollbackLines,
                                                maximum:
                                                    maxTerminalScrollbackLines,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Offstage(
                          offstage:
                              _activeSection !=
                              _ProfileEditorSection.appearance,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-appearance'),
                            child: SettingsSection(
                              anchorKey: _appearanceSectionKey,
                              title: context.l10n.appearance,
                              description:
                                  context.l10n.profileAppearanceDescription,
                              children: [
                                _ProfileFormGroup(
                                  key: const Key(
                                    'profile-editor-group-typography',
                                  ),
                                  title: context.l10n.typography,
                                  children: [
                                    _ProfileLabeledControl(
                                      label: context.l10n.fontFamily,
                                      child: TextFormField(
                                        key: const Key(
                                          'profile-editor-font-family',
                                        ),
                                        controller: _fontFamilyController,
                                        focusNode: _fontFamilyFocusNode,
                                        decoration: _profileFieldDecoration(),
                                        validator: (value) =>
                                            _requiredFieldError(
                                              value ?? '',
                                              context.l10n.fontFamily,
                                            ),
                                      ),
                                    ),
                                    SizedBox(height: theme.spacing.md),
                                    _ProfileSettingsGridRow(
                                      label:
                                          context.l10n.configurationFontMetrics,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 360,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Semantics(
                                                  label: context.l10n.fontSize,
                                                  container: true,
                                                  explicitChildNodes: true,
                                                  child: TextFormField(
                                                    key: const Key(
                                                      'profile-editor-font-size',
                                                    ),
                                                    controller:
                                                        _fontSizeController,
                                                    focusNode:
                                                        _fontSizeFocusNode,
                                                    decoration:
                                                        _profileFieldDecoration()
                                                            .copyWith(
                                                              suffixText: 'px',
                                                            ),
                                                    keyboardType:
                                                        const TextInputType.numberWithOptions(
                                                          decimal: true,
                                                        ),
                                                    validator: (value) =>
                                                        _positiveDoubleError(
                                                          value ?? '',
                                                          context.l10n.fontSize,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              SizedBox(width: theme.spacing.xl),
                                              Expanded(
                                                child: Semantics(
                                                  label:
                                                      context.l10n.lineHeight,
                                                  container: true,
                                                  explicitChildNodes: true,
                                                  child: TextFormField(
                                                    key: const Key(
                                                      'profile-editor-font-line-height',
                                                    ),
                                                    controller:
                                                        _lineHeightController,
                                                    focusNode:
                                                        _lineHeightFocusNode,
                                                    decoration: _profileFieldDecoration()
                                                        .copyWith(
                                                          suffixText:
                                                              Localizations.localeOf(
                                                                    context,
                                                                  ).languageCode ==
                                                                  'zh'
                                                              ? '倍'
                                                              : 'x height',
                                                        ),
                                                    keyboardType:
                                                        const TextInputType.numberWithOptions(
                                                          decimal: true,
                                                        ),
                                                    validator: (value) =>
                                                        _positiveDoubleError(
                                                          value ?? '',
                                                          context
                                                              .l10n
                                                              .lineHeight,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    KeyedSubtree(
                                      key: ValueKey<(String, bool)>((
                                        'fallback-fonts',
                                        _fallbackFontsExpanded,
                                      )),
                                      child: ExpansionTile(
                                        shape: const Border(),
                                        collapsedShape: const Border(),
                                        key: const Key(
                                          'profile-editor-fallback-fonts-expansion',
                                        ),
                                        initiallyExpanded:
                                            _fallbackFontsExpanded,
                                        onExpansionChanged: (expanded) =>
                                            setState(
                                              () => _fallbackFontsExpanded =
                                                  expanded,
                                            ),
                                        tilePadding: EdgeInsets.zero,
                                        minTileHeight: theme.controls.regular,
                                        dense: true,
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        childrenPadding: EdgeInsets.only(
                                          bottom: theme.spacing.md,
                                        ),
                                        title: Text(context.l10n.fallbackFonts),
                                        children: [
                                          _buildStringListEditor(
                                            context,
                                            title: context.l10n.fallbackFonts,
                                            showTitle: false,
                                            addKey: const Key(
                                              'profile-editor-add-fallback',
                                            ),
                                            addLabel:
                                                context.l10n.addFallbackFont,
                                            emptyLabel:
                                                context.l10n.noFallbackFonts,
                                            controllers: _fallbackControllers,
                                            fieldKeyPrefix:
                                                'profile-editor-fallback',
                                            compactRows: true,
                                            maxListHeight: 240,
                                            maxEntries:
                                                maxTerminalFontFallbackFamilies,
                                            limitEntryLabel: 'fallback fonts',
                                            onAdd: _addFallback,
                                            onRemove: _removeFallback,
                                            onMoveUp: (index) =>
                                                _moveFallback(index, index - 1),
                                            onMoveDown: (index) =>
                                                _moveFallback(index, index + 1),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: theme.spacing.md),
                                  ],
                                ),
                                _ProfileFormGroup(
                                  key: const Key('profile-editor-group-cursor'),
                                  title: context.l10n.cursor,
                                  children: [
                                    _ProfileLabeledControl(
                                      label: context.l10n.cursorShape,
                                      child: AppDropdownFormField<TerminalCursorShape>(
                                        key: const Key(
                                          'profile-editor-cursor-shape',
                                        ),
                                        initialValue: _cursorShape,
                                        isExpanded: true,
                                        iconSize: 18,
                                        menuMaxHeight: 240,
                                        borderRadius: BorderRadius.circular(
                                          theme.radius.md,
                                        ),
                                        decoration: _profileFieldDecoration(),
                                        items: TerminalCursorShape.values
                                            .map(
                                              (value) =>
                                                  DropdownMenuItem<
                                                    TerminalCursorShape
                                                  >(
                                                    value: value,
                                                    child: Text(switch (value
                                                        .name) {
                                                      'block' =>
                                                        context
                                                            .l10n
                                                            .cursorShapeBlock,
                                                      'underline' =>
                                                        context
                                                            .l10n
                                                            .cursorShapeUnderline,
                                                      _ =>
                                                        context
                                                            .l10n
                                                            .cursorShapeBar,
                                                    }),
                                                  ),
                                            )
                                            .toList(),
                                        onChanged: (value) {
                                          if (value == null) {
                                            return;
                                          }
                                          setState(() {
                                            _didEdit = true;
                                            _cursorShape = value;
                                          });
                                        },
                                      ),
                                    ),
                                    SizedBox(height: theme.spacing.md),
                                    _ProfileSettingsGridRow(
                                      label: context.l10n.blinkCursor,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Switch(
                                          key: const Key(
                                            'profile-editor-cursor-blink',
                                          ),
                                          value: _cursorBlink,
                                          onChanged: (value) {
                                            setState(() {
                                              _didEdit = true;
                                              _cursorBlink = value;
                                            });
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                _ProfileFormGroup(
                                  key: const Key('profile-editor-group-colors'),
                                  title: context.l10n.colors,
                                  children: [
                                    _buildThemePresetSection(context),
                                    SizedBox(height: theme.spacing.md),
                                    KeyedSubtree(
                                      key: ValueKey<(String, bool)>((
                                        'custom-colors',
                                        _customColorsExpanded,
                                      )),
                                      child: ExpansionTile(
                                        key: const Key(
                                          'profile-editor-custom-colors-expansion',
                                        ),
                                        initiallyExpanded:
                                            _customColorsExpanded,
                                        onExpansionChanged: (expanded) =>
                                            setState(
                                              () => _customColorsExpanded =
                                                  expanded,
                                            ),
                                        tilePadding: EdgeInsets.zero,
                                        minTileHeight: theme.controls.regular,
                                        dense: true,
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        childrenPadding: EdgeInsets.only(
                                          bottom: theme.spacing.md,
                                        ),
                                        title: Text(context.l10n.customColors),
                                        children: [
                                          _buildColorGroupSection(
                                            context,
                                            title: context.l10n.specialColors,
                                            description: context
                                                .l10n
                                                .profileSpecialColorsHelp,
                                            specs: _specialColorFieldSpecs,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildColorGroupSection(
                                            context,
                                            title: context.l10n.ansiNormal,
                                            description: context
                                                .l10n
                                                .profileNormalColorsHelp,
                                            specs: _normalAnsiColorFieldSpecs,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildColorGroupSection(
                                            context,
                                            title: context.l10n.ansiBright,
                                            description: context
                                                .l10n
                                                .profileBrightColorsHelp,
                                            specs: _brightAnsiColorFieldSpecs,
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
                        Offstage(
                          offstage:
                              _activeSection != _ProfileEditorSection.keys,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-keys'),
                            child: KeyedSubtree(
                              key: const Key(
                                'profile-editor-section-interaction',
                              ),
                              child: SettingsSection(
                                anchorKey: _keysSectionKey,
                                title: context.l10n.keys,
                                description:
                                    context.l10n.keysProfileDescription,
                                children: [
                                  KeyedSubtree(
                                    key: const Key(
                                      'profile-editor-group-selection',
                                    ),
                                    child: AppGroupedSection(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      children: [
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: theme.spacing.xl,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: 48,
                                            ),
                                            child: ToggleSettingRow(
                                              key: const Key(
                                                'profile-editor-copy-on-select',
                                              ),
                                              label: context.l10n.copyOnSelect,
                                              value: _copyOnSelect,
                                              onChanged: (value) {
                                                setState(() {
                                                  _didEdit = true;
                                                  _copyOnSelect = value;
                                                });
                                              },
                                            ),
                                          ),
                                        ),
                                        Divider(height: 1, color: theme.border),
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: theme.spacing.xl,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: 48,
                                            ),
                                            child: ToggleSettingRow(
                                              key: const Key(
                                                'profile-editor-alt-click-moves-cursor',
                                              ),
                                              label: context
                                                  .l10n
                                                  .altClickMovesCursor,
                                              value: _altClickMovesCursor,
                                              onChanged: (value) {
                                                setState(() {
                                                  _didEdit = true;
                                                  _altClickMovesCursor = value;
                                                });
                                              },
                                            ),
                                          ),
                                        ),
                                        Divider(height: 1, color: theme.border),
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: theme.spacing.xl,
                                          ),
                                          child: _ProfileSettingsGridRow(
                                            label: context.l10n.optionDragMode,
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                minHeight: 48,
                                              ),
                                              child: _buildOptionDragModeField(
                                                context,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Offstage(
                          offstage:
                              _activeSection !=
                              _ProfileEditorSection.automation,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-automation'),
                            child: SettingsSection(
                              anchorKey: _automationSectionKey,
                              title: context.l10n.automation,
                              description:
                                  context.l10n.automationProfileDescription,
                              children: [
                                _ProfileFormGroup(
                                  key: const Key(
                                    'profile-editor-group-triggers',
                                  ),
                                  title: context.l10n.triggers,
                                  children: [
                                    _ProfileRuleEditor(
                                      trigger: true,
                                      fieldKey: const Key(
                                        'profile-editor-triggers',
                                      ),
                                      label: context.l10n.rules,
                                      helperText: context.l10n.triggerExamples,
                                      controller: _triggersController,
                                      focusNode: _triggersFocusNode,
                                      validator: (value) =>
                                          _localizedProfileRuleError(
                                            context,
                                            _triggerLinesError(value ?? ''),
                                          ),
                                    ),
                                  ],
                                ),
                                _ProfileFormGroup(
                                  key: const Key(
                                    'profile-editor-group-switching',
                                  ),
                                  title: context.l10n.automaticProfileSwitching,
                                  description: context
                                      .l10n
                                      .automaticProfileSwitchingHelp,
                                  children: [
                                    _ProfileRuleEditor(
                                      fieldKey: const Key(
                                        'profile-editor-switch-rules',
                                      ),
                                      label: context.l10n.rules,
                                      controller: _switchRulesController,
                                      helperText: context
                                          .l10n
                                          .profileSwitchRuleExamples,
                                      focusNode: _switchRulesFocusNode,
                                      validator: (value) =>
                                          _localizedProfileRuleError(
                                            context,
                                            _switchRuleLinesError(value ?? ''),
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        Offstage(
                          offstage:
                              _activeSection != _ProfileEditorSection.advanced,
                          child: KeyedSubtree(
                            key: const Key('profile-editor-section-advanced'),
                            child: SettingsSection(
                              anchorKey: _advancedSectionKey,
                              title: context.l10n.advanced,
                              description:
                                  context.l10n.advancedProfileDescription,
                              children: [
                                _ProfileFormGroup(
                                  key: const Key(
                                    'profile-editor-group-integration',
                                  ),
                                  title: context.l10n.integration,
                                  children: [
                                    _ProfileIntegrationSetting(
                                      settingKey: const Key(
                                        'profile-editor-shell-integration',
                                      ),
                                      label: context.l10n.shellIntegration,
                                      description: context
                                          .l10n
                                          .shellIntegrationDescription,
                                      value: _shellIntegrationEnabled,
                                      onChanged: (value) {
                                        setState(() {
                                          _didEdit = true;
                                          _shellIntegrationEnabled = value;
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                if (showSideNavigation) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.chrome,
                          border: Border(
                            right: BorderSide(color: theme.border),
                          ),
                        ),
                        child: SizedBox(
                          width: sideNavigationWidth,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: theme.spacing.md,
                              vertical: theme.spacing.xxl,
                            ),
                            child: sectionNavigation,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ColoredBox(
                          color: mobile
                              ? context.groupedBackground
                              : theme.canvas,
                          child: scrollableSections,
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        left: pageInset,
                        top: compact ? theme.spacing.sm : theme.spacing.lg,
                        right: pageInset,
                      ),
                      child: sectionNavigation,
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: mobile
                            ? context.groupedBackground
                            : theme.canvas,
                        child: scrollableSections,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          footer: LayoutBuilder(
            builder: (context, constraints) {
              final hint = Text(
                context.l10n.configurationNewSessionHint,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
              );
              final cancel = AppActionButton(
                buttonKey: const Key('profile-editor-cancel'),
                tone: AppActionTone.secondary,
                label: context.l10n.cancel,
                onPressed: () => unawaited(_closeWithResult(null)),
              );
              final save = AppActionButton(
                buttonKey: const Key('profile-editor-save'),
                icon: AppIcons.save,
                label: context.l10n.save,
                onPressed: (!_didEdit && !widget.saveWhenPristine)
                    ? null
                    : () => unawaited(_save()),
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    hint,
                    SizedBox(height: theme.spacing.sm),
                    Row(
                      children: [
                        Expanded(child: cancel),
                        SizedBox(width: theme.spacing.sm),
                        Expanded(child: save),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: hint),
                  SizedBox(width: theme.spacing.lg),
                  cancel,
                  SizedBox(width: theme.spacing.sm),
                  save,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStringListEditor(
    BuildContext context, {
    required String title,
    bool showTitle = true,
    required Key addKey,
    required String addLabel,
    required String emptyLabel,
    required List<TextEditingController> controllers,
    required String fieldKeyPrefix,
    bool compactRows = false,
    double? maxListHeight,
    required int maxEntries,
    required String limitEntryLabel,
    required VoidCallback onAdd,
    required void Function(int index) onRemove,
    required void Function(int index) onMoveUp,
    required void Function(int index) onMoveDown,
  }) {
    final theme = context.appTheme;
    final canAdd = controllers.length < maxEntries;
    final rows = <Widget>[];
    for (var index = 0; index < controllers.length; index += 1) {
      rows.add(
        _buildStringListRow(
          context,
          title: title,
          controller: controllers[index],
          allControllers: controllers,
          fieldKeyPrefix: fieldKeyPrefix,
          index: index,
          itemCount: controllers.length,
          compact: compactRows,
          maxEntries: maxEntries,
          limitEntryLabel: limitEntryLabel,
          onRemove: onRemove,
          onMoveUp: onMoveUp,
          onMoveDown: onMoveDown,
        ),
      );
      if (compactRows && index != controllers.length - 1) {
        rows.add(Divider(height: 1, color: theme.border));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (showTitle)
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              )
            else
              const Spacer(),
            AppActionButton(
              buttonKey: addKey,
              tone: AppActionTone.ghost,
              size: AppActionSize.compact,
              icon: Icons.add,
              label: addLabel,
              tooltip: addLabel,
              onPressed: canAdd ? onAdd : null,
            ),
          ],
        ),
        if (controllers.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: theme.spacing.xs + 1),
            child: Text(
              emptyLabel,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
            ),
          ),
        if (controllers.isNotEmpty && compactRows)
          Padding(
            padding: EdgeInsets.only(top: theme.spacing.md),
            child: SizedBox(
              width: double.infinity,
              child: AppPanel(
                tone: AppPanelTone.chrome,
                padding: EdgeInsets.zero,
                borderRadius: BorderRadius.circular(theme.radius.md),
                border: Border.all(
                  color: theme.borderStrong.withValues(alpha: 0.72),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(theme.radius.md),
                  child: maxListHeight == null
                      ? Column(children: rows)
                      : _ProfileBoundedEditorList(
                          height: math.min(
                            maxListHeight,
                            controllers.length * 48.0 +
                                math.max(controllers.length - 1, 0),
                          ),
                          children: rows,
                        ),
                ),
              ),
            ),
          )
        else if (controllers.isNotEmpty)
          ...rows,
      ],
    );
  }

  Widget _buildStringListRow(
    BuildContext context, {
    required String title,
    required TextEditingController controller,
    required List<TextEditingController> allControllers,
    required String fieldKeyPrefix,
    required int index,
    required int itemCount,
    required bool compact,
    required int maxEntries,
    required String limitEntryLabel,
    required void Function(int index) onRemove,
    required void Function(int index) onMoveUp,
    required void Function(int index) onMoveDown,
  }) {
    final theme = context.appTheme;
    final row = Row(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: '$title ${index + 1}',
            child: TextFormField(
              key: Key('$fieldKeyPrefix-$index'),
              controller: controller,
              decoration: compact
                  ? _integratedRowDecoration(
                      context,
                      hintText: '$title ${index + 1}',
                    )
                  : InputDecoration(labelText: '$title ${index + 1}'),
              validator: (_) => index == 0
                  ? _stringListLimitError(
                      controllers: allControllers,
                      maxEntries: maxEntries,
                      entryLabel: limitEntryLabel,
                    )
                  : null,
            ),
          ),
        ),
        if (compact) ...[
          SizedBox(width: theme.spacing.sm),
          Container(width: 1, height: 24, color: theme.border),
          SizedBox(width: theme.spacing.sm),
        ] else
          SizedBox(width: theme.spacing.sm),
        _buildListActionButton(
          buttonKey: Key('$fieldKeyPrefix-$index-up'),
          tooltip: context.l10n.moveUp,
          onPressed: index == 0 ? null : () => onMoveUp(index),
          icon: Icons.arrow_upward,
        ),
        _buildListActionButton(
          buttonKey: Key('$fieldKeyPrefix-$index-down'),
          tooltip: context.l10n.moveDown,
          onPressed: index == itemCount - 1 ? null : () => onMoveDown(index),
          icon: Icons.arrow_downward,
        ),
        _buildListActionButton(
          buttonKey: Key('$fieldKeyPrefix-$index-remove'),
          tooltip: context.l10n.remove,
          onPressed: () => onRemove(index),
          icon: Icons.delete_outline,
        ),
      ],
    );

    if (compact) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: EdgeInsets.only(right: theme.spacing.sm),
          child: row,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: theme.spacing.sm),
      child: row,
    );
  }

  InputDecoration _profileFieldDecoration({String? hintText}) {
    return InputDecoration(
      hintText: hintText,
      floatingLabelBehavior: FloatingLabelBehavior.never,
    );
  }

  InputDecoration _integratedRowDecoration(
    BuildContext context, {
    required String hintText,
  }) {
    final theme = context.appTheme;
    final focusBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(theme.radius.md),
      borderSide: BorderSide(color: theme.focusRing, width: 1.5),
    );
    return InputDecoration(
      hintText: hintText,
      isDense: false,
      filled: false,
      fillColor: Colors.transparent,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      focusedBorder: focusBorder,
      errorBorder: focusBorder.copyWith(
        borderSide: BorderSide(color: theme.danger),
      ),
      focusedErrorBorder: focusBorder.copyWith(
        borderSide: BorderSide(color: theme.danger, width: 1.5),
      ),
      constraints: const BoxConstraints(minHeight: 48),
      contentPadding: EdgeInsets.symmetric(
        horizontal: theme.spacing.xl,
        vertical: theme.spacing.md,
      ),
    );
  }

  Widget _buildEnvEditor(BuildContext context) {
    final theme = context.appTheme;
    final canAdd = _envControllers.length < maxTerminalEnvironmentEntries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.environmentVariables,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            AppActionButton(
              buttonKey: const Key('profile-editor-add-env'),
              tone: AppActionTone.ghost,
              size: AppActionSize.compact,
              icon: Icons.add,
              label: context.l10n.addVariable,
              tooltip: context.l10n.addVariable,
              onPressed: canAdd ? _addEnv : null,
            ),
          ],
        ),
        if (_envControllers.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: theme.spacing.xs + 1),
            child: Text(
              context.l10n.noEnvironmentVariables,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
            ),
          ),
        if (_envControllers.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: theme.spacing.md),
            child: SizedBox(
              width: double.infinity,
              child: AppPanel(
                tone: AppPanelTone.chrome,
                padding: EdgeInsets.zero,
                borderRadius: BorderRadius.circular(theme.radius.md),
                border: Border.all(
                  color: theme.borderStrong.withValues(alpha: 0.72),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        left: theme.spacing.md,
                        top: theme.spacing.sm,
                        right: theme.spacing.sm,
                        bottom: theme.spacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.key,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: theme.textMuted),
                            ),
                          ),
                          SizedBox(width: theme.spacing.md),
                          Expanded(
                            child: Text(
                              context.l10n.value,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: theme.textMuted),
                            ),
                          ),
                          SizedBox(
                            width: theme.controls.dense * 3 + theme.spacing.sm,
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: theme.border),
                    for (
                      var index = 0;
                      index < _envControllers.length;
                      index += 1
                    ) ...[
                      Padding(
                        padding: EdgeInsets.only(right: theme.spacing.sm),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Semantics(
                                container: true,
                                explicitChildNodes: true,
                                label: context.l10n.environmentVariableKey(
                                  index + 1,
                                ),
                                child: TextFormField(
                                  key: Key('profile-editor-env-key-$index'),
                                  controller:
                                      _envControllers[index].keyController,
                                  focusNode:
                                      _envControllers[index].keyFocusNode,
                                  decoration: _integratedRowDecoration(
                                    context,
                                    hintText: context.l10n.variableName,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                  validator: (_) => _envKeyError(index),
                                ),
                              ),
                            ),
                            SizedBox(width: theme.spacing.md),
                            Expanded(
                              child: Semantics(
                                container: true,
                                explicitChildNodes: true,
                                label: context.l10n.environmentVariableValue(
                                  index + 1,
                                ),
                                child: TextFormField(
                                  key: Key('profile-editor-env-value-$index'),
                                  controller:
                                      _envControllers[index].valueController,
                                  decoration: _integratedRowDecoration(
                                    context,
                                    hintText: context.l10n.value,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: theme.spacing.sm),
                            Container(
                              width: 1,
                              height: 24,
                              color: theme.border,
                            ),
                            SizedBox(width: theme.spacing.sm),
                            _buildListActionButton(
                              buttonKey: Key('profile-editor-env-$index-up'),
                              tooltip: context.l10n.moveUp,
                              onPressed: index == 0
                                  ? null
                                  : () => _moveEnv(index, index - 1),
                              icon: Icons.arrow_upward,
                            ),
                            _buildListActionButton(
                              buttonKey: Key('profile-editor-env-$index-down'),
                              tooltip: context.l10n.moveDown,
                              onPressed: index == _envControllers.length - 1
                                  ? null
                                  : () => _moveEnv(index, index + 1),
                              icon: Icons.arrow_downward,
                            ),
                            _buildListActionButton(
                              buttonKey: Key(
                                'profile-editor-env-remove-$index',
                              ),
                              tooltip: context.l10n.removeVariable,
                              onPressed: () => _removeEnv(index),
                              icon: Icons.delete_outline,
                            ),
                          ],
                        ),
                      ),
                      if (index != _envControllers.length - 1)
                        Divider(height: 1, color: theme.border),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildListActionButton({
    required Key buttonKey,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return AppActionButton(
      buttonKey: buttonKey,
      tone: AppActionTone.ghost,
      size: AppActionSize.dense,
      tooltip: tooltip,
      icon: icon,
      onPressed: onPressed,
    );
  }

  Widget _buildColorGroupSection(
    BuildContext context, {
    required String title,
    required String description,
    required List<_ColorFieldSpec> specs,
  }) {
    final theme = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        SizedBox(height: theme.spacing.xs + 1),
        Text(
          description,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: theme.textSubtle),
        ),
        for (var index = 0; index < specs.length; index += 1) ...[
          if (index == 0)
            SizedBox(height: theme.spacing.md)
          else
            Padding(
              padding: EdgeInsets.symmetric(vertical: theme.spacing.xs),
              child: Divider(height: 1, color: theme.border),
            ),
          _buildColorField(context, specs[index]),
        ],
      ],
    );
  }

  Widget _buildColorField(BuildContext context, _ColorFieldSpec spec) {
    final controller = _colorControllerForSpec(spec);
    return ColorSettingRow(
      label: context.l10n.profileColorName('${spec.group}_${spec.slot}'),
      controller: controller,
      focusNode: _colorFocusNodeForSpec(spec),
      inputKey: spec.inputKey,
      swatchKey: spec.swatchKey,
      pickKey: spec.pickKey,
      resetKey: spec.resetKey,
      errorText: _colorErrors[spec.fieldKey],
      onChanged: (value) => _handleColorChanged(spec.fieldKey, value),
      onBlurNormalize: () => _normalizeColorField(spec.fieldKey, controller),
      onPick: () => unawaited(_pickColor(context, spec.fieldKey, controller)),
      onReset: () => _resetColorField(spec.fieldKey, controller),
    );
  }

  Widget _buildThemePresetSection(BuildContext context) {
    final theme = context.appTheme;
    final selectedPreset = _selectedThemePreset;
    final selectedId = _usesAppThemeColors
        ? 'follow-app'
        : selectedPreset?.id ?? 'custom';
    final draftPalette = _paletteFromControllerValues();
    final preview = resolveTerminalColors(
      context,
      profileAppearance: TerminalProfileAppearance(colors: draftPalette),
    ).viewport;
    final normal = draftPalette.resolveWith().normal;
    final previewColors = [
      for (final hex in [
        normal.black,
        normal.red,
        normal.green,
        normal.yellow,
        normal.blue,
        normal.magenta,
        normal.cyan,
        normal.white,
      ])
        terminalViewportColorFromHex(hex)!,
    ];

    return Column(
      key: const Key('profile-editor-theme-presets'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(
          key: Key('profile-editor-theme-preset-selected-$selectedId'),
          child: _ProfileSettingsGridRow(
            label: context.l10n.themePresets,
            child: AppDropdownFormField<String>(
              key: const Key('profile-editor-theme-preset-dropdown'),
              initialValue: selectedId,
              isExpanded: true,
              iconSize: 18,
              decoration: _profileFieldDecoration(),
              items: [
                if (selectedId == 'custom')
                  DropdownMenuItem(
                    key: const Key('profile-editor-theme-preset-custom'),
                    value: 'custom',
                    child: Text(context.l10n.customColors),
                  ),
                DropdownMenuItem(
                  key: const Key('profile-editor-theme-preset-follow-app'),
                  value: 'follow-app',
                  child: Text(context.l10n.followApplicationThemeColors),
                ),
                for (final preset in terminalThemePresets)
                  DropdownMenuItem(
                    key: Key('profile-editor-theme-preset-${preset.id}'),
                    value: preset.id,
                    child: Text(preset.name),
                  ),
              ],
              onChanged: (value) {
                if (value == 'follow-app') {
                  _followAppThemeColors();
                  return;
                }
                final preset = terminalThemePresets
                    .where((candidate) => candidate.id == value)
                    .firstOrNull;
                if (preset != null) _applyThemePreset(preset);
              },
            ),
          ),
        ),
        SizedBox(height: theme.spacing.sm),
        LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: EdgeInsets.only(
              left:
                  constraints.maxWidth < 520 ||
                      MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3
                  ? 0
                  : 132,
            ),
            child: Semantics(
              container: true,
              label: context.l10n.preview,
              child: Container(
                key: const Key('profile-editor-terminal-preview'),
                padding: EdgeInsets.all(theme.spacing.md),
                decoration: BoxDecoration(
                  color: preview.canvasBackground,
                  borderRadius: BorderRadius.circular(theme.radius.md),
                  border: Border.all(color: theme.border),
                ),
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.5,
                    color: preview.foreground,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: theme.spacing.sm,
                        children: [
                          Text(context.l10n.terminalColorPreviewText),
                          Container(
                            width: 7,
                            height: 15,
                            color: preview.cursor,
                          ),
                        ],
                      ),
                      SizedBox(height: theme.spacing.xs),
                      Container(
                        color: preview.selection,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(context.l10n.terminalColorPreviewSelection),
                      ),
                      SizedBox(height: theme.spacing.sm),
                      Wrap(
                        spacing: theme.spacing.sm,
                        runSpacing: theme.spacing.xs,
                        children: [
                          for (final color in previewColors)
                            Container(
                              width: 22,
                              height: 12,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionDragModeField(BuildContext context) {
    const modes = TerminalOptionDragMode.values;
    if (modes.length == 1) {
      return Text(
        _localizedOptionDragModeLabel(modes.single),
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: context.appTheme.textSubtle),
      );
    }

    return SegmentedButton<TerminalOptionDragMode>(
      key: const Key('profile-editor-option-drag-mode'),
      segments: [
        for (final mode in modes)
          ButtonSegment<TerminalOptionDragMode>(
            value: mode,
            label: Text(
              _localizedOptionDragModeLabel(mode),
              key: Key('profile-editor-option-drag-${mode.name}'),
            ),
          ),
      ],
      selected: {_optionDragMode},
      showSelectedIcon: true,
      expandedInsets: EdgeInsets.zero,
      onSelectionChanged: (selection) {
        if (selection.isEmpty) {
          return;
        }
        setState(() {
          _didEdit = true;
          _optionDragMode = selection.single;
        });
      },
    );
  }

  String _localizedOptionDragModeLabel(TerminalOptionDragMode mode) {
    return switch (mode) {
      TerminalOptionDragMode.normalSelection => context.l10n.normalSelection,
      TerminalOptionDragMode.blockSelection => context.l10n.blockSelection,
    };
  }

  Future<void> _pickColor(
    BuildContext context,
    String fieldKey,
    TextEditingController controller,
  ) async {
    final initialHex = _validateOptionalHexColor(controller.text) == null
        ? controller.text.trim().isEmpty
              ? null
              : normalizeHexColor(controller.text)
        : null;
    final result = await showDialog<_ColorPickerResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _ColorPickerDialog(initialHex: initialHex),
    );
    if (result == null || !result.applied) {
      return;
    }
    _applyPickedColor(fieldKey, controller, result.hexValue);
  }
}

class _EnvEntryControllers {
  _EnvEntryControllers({
    required this.keyController,
    required this.valueController,
    required this.keyFocusNode,
  });

  final TextEditingController keyController;
  final TextEditingController valueController;
  final FocusNode keyFocusNode;

  void dispose() {
    keyController.dispose();
    valueController.dispose();
    keyFocusNode.dispose();
  }
}

class _ProfileFormGroup extends StatelessWidget {
  const _ProfileFormGroup({
    super.key,
    this.title,
    this.description,
    required this.children,
  });

  final String? title;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: AppSettingsSection(
        title: title,
        children: [
          if (description != null) ...[
            Text(description!, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
          ],
          ...children,
        ],
      ),
    );
  }
}

class _ProfileLabeledControl extends StatelessWidget {
  const _ProfileLabeledControl({
    required this.label,
    this.helperText,
    required this.child,
  });
  final String label;
  final String? helperText;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      AppConfigurationField(label: label, helper: helperText, child: child);
}

class _ProfileSettingsGridRow extends StatelessWidget {
  const _ProfileSettingsGridRow({
    required this.label,
    this.helperText,
    this.trailingText,
    required this.child,
  });
  final String label;
  final String? helperText;
  final String? trailingText;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppConfigurationField(
    label: label,
    helper: helperText,
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: label,
            child: child,
          ),
        ),
        if (trailingText != null) ...[
          SizedBox(width: context.appTheme.spacing.lg),
          Text(trailingText!, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    ),
  );
}

class _ProfileIntegrationSetting extends StatelessWidget {
  const _ProfileIntegrationSetting({
    required this.settingKey,
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final Key settingKey;
  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ToggleSettingRow(
          key: settingKey,
          label: label,
          description: description,
          value: value,
          onChanged: onChanged,
        ),
        SizedBox(height: theme.spacing.sm),
        Semantics(
          label: value
              ? context.l10n.enabledStatus
              : context.l10n.disabledStatus,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                value ? Icons.check_circle : Icons.remove_circle_outline,
                size: 16,
                color: value ? theme.success : theme.textSubtle,
              ),
              SizedBox(width: theme.spacing.sm),
              Text(
                value
                    ? context.l10n.enabledStatus
                    : context.l10n.disabledStatus,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: value ? theme.success : theme.textSubtle,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileBoundedEditorList extends StatefulWidget {
  const _ProfileBoundedEditorList({
    required this.height,
    required this.children,
  });

  final double height;
  final List<Widget> children;

  @override
  State<_ProfileBoundedEditorList> createState() =>
      _ProfileBoundedEditorListState();
}

class _ProfileBoundedEditorListState extends State<_ProfileBoundedEditorList> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showScrollbar = widget.children.length * 24 > widget.height;
    return SizedBox(
      height: widget.height,
      child: Scrollbar(
        controller: _controller,
        thumbVisibility: showScrollbar,
        trackVisibility: showScrollbar,
        interactive: true,
        thickness: context.appTheme.spacing.sm,
        radius: Radius.circular(context.appTheme.radius.sm),
        child: ListView(
          controller: _controller,
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          children: widget.children,
        ),
      ),
    );
  }
}

class _ProfileRuleEditor extends StatefulWidget {
  const _ProfileRuleEditor({
    this.trigger = false,
    required this.fieldKey,
    required this.label,
    this.helperText,
    required this.controller,
    required this.focusNode,
    required this.validator,
  });

  final bool trigger;
  final Key fieldKey;
  final String label;
  final String? helperText;
  final TextEditingController controller;
  final FocusNode focusNode;
  final FormFieldValidator<String> validator;

  @override
  State<_ProfileRuleEditor> createState() => _ProfileRuleEditorState();
}

class _ProfileRuleEditorState extends State<_ProfileRuleEditor> {
  String? _error;
  bool _structured = false;

  Future<void> _editRule(List<String> lines, int? index) async {
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    String t(String en, String cn) => zh ? cn : en;
    final source = index == null ? '' : lines[index];
    final trigger = widget.trigger;
    final separator = source.indexOf(trigger ? '=>' : ':');
    final prefix = (separator < 0 ? source : source.substring(0, separator))
        .trim();
    final suffix = separator < 0
        ? ''
        : source.substring(separator + (trigger ? 2 : 1)).trim();
    var kind = trigger
        ? (suffix.toLowerCase().startsWith('send:') ? 'send' : 'notify')
        : (['host', 'user', 'dir'].contains(prefix) ? prefix : 'host');
    var pattern = trigger ? prefix : suffix;
    var response = trigger && kind == 'send'
        ? suffix.substring(5).trimLeft()
        : '';
    String? error;
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AppDialogScaffold(
          width: 440,
          title: trigger
              ? context.l10n.triggers
              : context.l10n.automaticProfileSwitching,
          body: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                AppDropdownFormField<String>(
                  initialValue: kind,
                  items: [
                    for (final value
                        in trigger
                            ? ['notify', 'send']
                            : ['host', 'user', 'dir'])
                      DropdownMenuItem(
                        value: value,
                        child: Text(switch (value) {
                          'notify' => t('Notify', '通知'),
                          'send' => t('Send text', '发送文本'),
                          'host' => context.l10n.host,
                          'user' => context.l10n.user,
                          _ => t('Directory', '目录'),
                        }),
                      ),
                  ],
                  onChanged: (value) => refresh(() => kind = value ?? kind),
                ),
                TextFormField(
                  initialValue: pattern,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: trigger
                        ? t('Regular expression', '正则表达式')
                        : t('Match pattern', '匹配模式'),
                    errorText: error,
                  ),
                  onChanged: (value) => pattern = value,
                ),
                if (kind == 'send')
                  TextFormField(
                    initialValue: response,
                    decoration: InputDecoration(
                      labelText: t('Response text', '响应文本'),
                    ),
                    onChanged: (value) => response = value,
                  ),
              ],
            ),
          ),
          footer: OverflowBar(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () {
                  final line = trigger
                      ? '$pattern => ${kind == 'send' ? 'send: $response' : 'notify'}'
                      : '$kind:$pattern';
                  final issue = widget.validator(line);
                  if (issue != null) {
                    refresh(() => error = issue);
                    return;
                  }
                  Navigator.pop(dialog, line);
                },
                child: Text(t('Apply', '应用')),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (index == null) {
      lines.add(result);
    } else {
      lines[index] = result;
    }
    setState(() => widget.controller.text = lines.join('\n'));
  }

  String? _validate(String? value) {
    final error = widget.validator(value);
    if (_error != error) {
      _error = error;
      // Form validation may run during a build. Publish its sibling message
      // after that frame instead of rebuilding another FormField mid-build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    return error;
  }

  @override
  Widget build(BuildContext context) {
    final fieldKey = widget.fieldKey;
    final label = widget.label;
    final helperText = widget.helperText;
    final controller = widget.controller;
    final focusNode = widget.focusNode;
    final theme = context.appTheme;
    final textTheme = Theme.of(context).textTheme;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(theme.radius.md),
      borderSide: BorderSide(color: theme.borderStrong),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.titleSmall?.copyWith(
            color: theme.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: theme.spacing.sm),
        TextButton.icon(
          icon: Icon(_structured ? Icons.code : Icons.list),
          label: Text(
            Localizations.localeOf(context).languageCode == 'zh'
                ? (_structured ? '高级文本模式' : '逐条编辑')
                : (_structured ? 'Advanced text' : 'Edit individual rules'),
          ),
          onPressed: () => setState(() => _structured = !_structured),
        ),
        if (_structured)
          Builder(
            builder: (context) {
              final lines = controller.text
                  .split('\n')
                  .where((line) => line.trim().isNotEmpty)
                  .toList();
              return Column(
                children: [
                  for (var i = 0; i < lines.length; i++)
                    ListTile(
                      title: Text(lines[i]),
                      onTap: () => _editRule(lines, i),
                      trailing: IconButton(
                        tooltip: context.l10n.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          lines.removeAt(i);
                          setState(() => controller.text = lines.join('\n'));
                        },
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => _editRule(lines, null),
                    icon: const Icon(Icons.add),
                    label: Text(
                      Localizations.localeOf(context).languageCode == 'zh'
                          ? '添加规则'
                          : 'Add rule',
                    ),
                  ),
                ],
              );
            },
          ),
        Offstage(
          offstage: _structured,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: label,
            child: TextFormField(
              key: fieldKey,
              controller: controller,
              focusNode: focusNode,
              minLines: 5,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              style: textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
              decoration: context.usesMobileNavigation
                  ? const InputDecoration(contentPadding: EdgeInsets.all(12))
                  : InputDecoration(
                      filled: true,
                      fillColor: theme.chrome,
                      border: outline,
                      enabledBorder: outline,
                      focusedBorder: outline.copyWith(
                        borderSide: BorderSide(
                          color: theme.focusRing,
                          width: 1.6,
                        ),
                      ),
                      errorBorder: outline.copyWith(
                        borderSide: BorderSide(color: theme.danger),
                      ),
                      focusedErrorBorder: outline.copyWith(
                        borderSide: BorderSide(color: theme.danger, width: 1.6),
                      ),
                      contentPadding: EdgeInsets.all(theme.spacing.xl),
                    ),
              validator: _validate,
              // macOS exposes the editable field as a leaf. Keep its error
              // decoration for validation styling, but announce a sibling below.
              errorBuilder: (_, _) => const SizedBox.shrink(),
              onTapOutside: (_) => focusNode.unfocus(),
            ),
          ),
        ),
        if (_error != null) ...[
          SizedBox(height: theme.spacing.sm),
          Semantics(
            container: true,
            liveRegion: true,
            label: _error,
            excludeSemantics: true,
            child: Text(
              _error!,
              style: textTheme.bodySmall?.copyWith(color: theme.danger),
            ),
          ),
        ],
        if (helperText != null) ...[
          SizedBox(height: theme.spacing.sm),
          Text(
            helperText,
            style: textTheme.bodySmall?.copyWith(color: theme.textSubtle),
          ),
        ],
      ],
    );
  }
}

class _ProfileEditorSectionNavItem extends StatelessWidget {
  const _ProfileEditorSectionNavItem({
    super.key,
    required this.spec,
    required this.selected,
    required this.dirty,
    required this.vertical,
    required this.focusNode,
    required this.focusOrder,
    required this.onReset,
    required this.onTap,
  });

  final _ProfileEditorSectionSpec spec;
  final bool selected;
  final bool dirty;
  final bool vertical;
  final FocusNode? focusNode;
  final double focusOrder;
  final VoidCallback onReset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sectionLabel = context.l10n.profileSectionName(spec.section.name);
    final foreground = selected ? theme.textPrimary : theme.textMuted;
    final background = selected ? theme.selected : Colors.transparent;
    final select = Semantics(
      identifier: 'profile-editor-nav-${spec.section.name}',
      button: true,
      selected: selected,
      label: context.l10n.profileSectionSemantics(
        sectionLabel,
        dirty.toString(),
      ),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        focusNode: focusNode,
        onTap: onTap,
        borderRadius: BorderRadius.circular(theme.radius.lg),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: theme.spacing.md,
            vertical: theme.spacing.sm,
          ),
          child: Row(
            mainAxisSize: vertical ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Icon(spec.icon, size: AppIconSize.navigation, color: foreground),
              SizedBox(width: theme.spacing.sm),
              Flexible(
                child: Text(
                  sectionLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (dirty) ...[
                SizedBox(width: theme.spacing.xs),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: theme.warning,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return FocusTraversalOrder(
      order: NumericFocusOrder(focusOrder),
      child: Padding(
        padding: EdgeInsets.only(
          right: vertical ? 0 : theme.spacing.xs,
          bottom: vertical ? theme.spacing.sm : 0,
        ),
        child: Material(
          color: Colors.transparent,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            constraints: BoxConstraints(
              minHeight: context.adaptiveControlHeight(32),
              minWidth: vertical ? 0 : 118,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(theme.radius.lg),
            ),
            child: Row(
              mainAxisSize: vertical ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (vertical) Expanded(child: select) else select,
                if (dirty)
                  Padding(
                    padding: EdgeInsets.only(right: theme.spacing.xs),
                    child: Overlay.wrap(
                      alwaysSizeToContent: true,
                      clipBehavior: Clip.none,
                      child: IconButton(
                        key: Key('profile-editor-reset-${spec.section.name}'),
                        tooltip: context.l10n.resetProfileSection(sectionLabel),
                        onPressed: onReset,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.restore,
                          size: 18,
                          semanticLabel: context.l10n.resetProfileSection(
                            sectionLabel,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorPickerResult {
  const _ColorPickerResult({required this.applied, this.hexValue});

  final bool applied;
  final String? hexValue;
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initialHex});

  final String? initialHex;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late final TextEditingController _hexController;
  late HSVColor _workingHsv;
  late bool _inheritsDefault;
  String? _hexError;

  @override
  void initState() {
    super.initState();
    final initialColor = widget.initialHex == null
        ? null
        : parseOptionalHexColor(widget.initialHex!);
    _inheritsDefault = widget.initialHex == null;
    _workingHsv = HSVColor.fromColor(initialColor ?? Colors.white);
    _hexController = TextEditingController(
      text: widget.initialHex ?? hsvColorToHex(_workingHsv),
    );
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _setWorkingHsv(HSVColor color) {
    final normalized = hsvColorToHex(color);
    setState(() {
      _inheritsDefault = false;
      _workingHsv = color.withAlpha(1);
      _setHexText(normalized);
      _hexError = null;
    });
  }

  void _handleHexChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _hexError = null;
      });
      return;
    }

    try {
      final normalized = normalizeHexColor(trimmed);
      setState(() {
        _inheritsDefault = false;
        _workingHsv = hexToHsvColor(normalized);
        _hexError = null;
      });
    } on FormatException {
      setState(() {
        _hexError = context.l10n.hexColorValidation;
      });
    }
  }

  void _normalizeHexField() {
    final trimmed = _hexController.text.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _hexError = null;
      });
      return;
    }

    try {
      final normalized = normalizeHexColor(trimmed);
      setState(() {
        _inheritsDefault = false;
        _workingHsv = hexToHsvColor(normalized);
        _setHexText(normalized);
        _hexError = null;
      });
    } on FormatException {
      setState(() {
        _hexError = context.l10n.hexColorValidation;
      });
    }
  }

  void _setHexText(String value) {
    if (_hexController.text == value) {
      return;
    }
    _hexController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final previewColor = _workingHsv.toColor();
    final previewHex = hsvColorToHex(_workingHsv);
    final applyEnabled =
        _inheritsDefault ||
        (_hexController.text.trim().isNotEmpty && _hexError == null);
    return AppDialogScaffold(
      key: const Key('color-picker-dialog'),
      title: context.l10n.pickColor,
      onClose: () {
        Navigator.of(context).pop(const _ColorPickerResult(applied: false));
      },
      height: 560,
      expandBody: true,
      constraints: const BoxConstraints(maxWidth: 480),
      headerPadding: EdgeInsets.fromLTRB(
        theme.spacing.xl,
        theme.spacing.lg,
        theme.spacing.xl,
        theme.spacing.sm,
      ),
      bodyPadding: EdgeInsets.fromLTRB(
        theme.spacing.xl,
        theme.spacing.md,
        theme.spacing.xl,
        theme.spacing.md,
      ),
      footerPadding: EdgeInsets.fromLTRB(
        theme.spacing.xl,
        theme.spacing.sm,
        theme.spacing.xl,
        theme.spacing.md,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 440;
          final previewCard = DecoratedBox(
            decoration: BoxDecoration(
              color: theme.chrome.withValues(alpha: 0.36),
              borderRadius: BorderRadius.circular(theme.radius.lg),
              border: Border.all(color: theme.border),
            ),
            child: Padding(
              padding: EdgeInsets.all(theme.spacing.sm + 1),
              child: Row(
                children: [
                  Container(
                    key: const Key('color-picker-preview'),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _inheritsDefault ? theme.chrome : previewColor,
                      borderRadius: BorderRadius.circular(theme.radius.md),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: _inheritsDefault
                        ? Icon(
                            Icons.colorize_outlined,
                            size: 16,
                            color: theme.textMuted,
                          )
                        : null,
                  ),
                  SizedBox(width: theme.spacing.md),
                  Expanded(
                    child: Text(
                      _inheritsDefault
                          ? context.l10n.inheritingDefaultTerminalColor
                          : context.l10n.currentColorValue(previewHex),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: theme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

          final hexField = TextField(
            key: const Key('color-picker-hex'),
            controller: _hexController,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
            ],
            decoration: InputDecoration(
              hintText: context.l10n.hexColorOrEmpty,
              error: _hexError == null ? null : const SizedBox.shrink(),
            ),
            onChanged: _handleHexChanged,
            onEditingComplete: _normalizeHexField,
            onTapOutside: (_) {
              _normalizeHexField();
              FocusScope.of(context).unfocus();
            },
          );

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (compact) ...[
                  previewCard,
                  SizedBox(height: theme.spacing.sm + 1),
                  Text(
                    context.l10n.hex,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: theme.spacing.xs),
                  hexField,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: previewCard),
                      SizedBox(width: theme.spacing.md),
                      SizedBox(
                        width: 132,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.hex,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: theme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            SizedBox(height: theme.spacing.xs),
                            hexField,
                          ],
                        ),
                      ),
                    ],
                  ),
                if (_hexError != null)
                  Padding(
                    padding: EdgeInsets.only(top: theme.spacing.sm),
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      label: _hexError,
                      excludeSemantics: true,
                      child: Text(
                        _hexError!,
                        style: TextStyle(color: theme.danger),
                      ),
                    ),
                  ),
                SizedBox(height: theme.spacing.md),
                Text(
                  context.l10n.palette,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: theme.spacing.sm),
                ColorPickerPalette(
                  key: const Key('color-picker-palette'),
                  color: _workingHsv,
                  aspectRatio: 2.4,
                  onChanged: _setWorkingHsv,
                ),
                SizedBox(height: theme.spacing.sm),
                Text(
                  context.l10n.hue,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: theme.spacing.xs + 1),
                HueSlider(
                  key: const Key('color-picker-hue-slider'),
                  color: _workingHsv,
                  onChanged: _setWorkingHsv,
                ),
              ],
            ),
          );
        },
      ),
      footer: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.end,
        spacing: theme.spacing.sm,
        children: [
          AppActionButton(
            buttonKey: const Key('color-picker-reset'),
            tone: AppActionTone.ghost,
            label: context.l10n.resetToDefault,
            onPressed: () {
              Navigator.of(
                context,
              ).pop(const _ColorPickerResult(applied: true, hexValue: null));
            },
          ),
          Wrap(
            spacing: theme.spacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppActionButton(
                buttonKey: const Key('color-picker-cancel'),
                tone: AppActionTone.secondary,
                label: context.l10n.cancel,
                onPressed: () {
                  Navigator.of(
                    context,
                  ).pop(const _ColorPickerResult(applied: false));
                },
              ),
              AppActionButton(
                buttonKey: const Key('color-picker-apply'),
                icon: Icons.check_rounded,
                label: context.l10n.apply,
                onPressed: applyEnabled
                    ? () {
                        Navigator.of(context).pop(
                          _ColorPickerResult(
                            applied: true,
                            hexValue: _inheritsDefault
                                ? null
                                : hsvColorToHex(_workingHsv),
                          ),
                        );
                      }
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
