import 'package:flutter/material.dart';

/// Supplemental help without permanent prose in a configuration form.
class AppSettingHelp extends StatelessWidget {
  const AppSettingHelp({required this.message, required this.label, super.key});
  final String message;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tooltipKey = GlobalKey<TooltipState>();
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    return Tooltip(
      key: tooltipKey,
      message: message,
      child: IconButton(
        icon: Icon(
          Icons.info_outline,
          size: 18,
          semanticLabel: zh ? '$label说明' : 'About $label',
        ),
        onPressed: () => tooltipKey.currentState?.ensureTooltipVisible(),
      ),
    );
  }
}

/// A field's supplemental action appears before its disclosure indicator.
class AppFieldAccessory extends InheritedWidget {
  const AppFieldAccessory({
    required this.accessory,
    required super.child,
    super.key,
  });
  final Widget accessory;
  static Widget? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AppFieldAccessory>()
      ?.accessory;
  @override
  bool updateShouldNotify(AppFieldAccessory oldWidget) =>
      accessory != oldWidget.accessory;
}
