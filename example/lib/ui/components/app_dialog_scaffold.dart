import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../foundation/app_theme_tokens.dart';
import 'app_action_button.dart';
import 'app_grouped_section.dart';
import 'app_mobile_header.dart';
import 'app_panel.dart';

class AppDialogScaffold extends StatelessWidget {
  const AppDialogScaffold({
    super.key,
    required this.title,
    required this.body,
    this.leading,
    this.actions = const [],
    this.subtitle,
    this.footer,
    this.onClose,
    this.closeTooltip,
    this.insetPadding,
    this.constraints,
    this.width,
    this.height,
    this.expandBody = false,
    this.constrainBody = false,
    this.headerPadding,
    this.bodyPadding,
    this.footerPadding,
    this.titleTextStyle,
    this.titleMaxLines,
    this.subtitleTextStyle,
    this.centerInViewport = true,
    this.borderRadius,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? footer;
  final VoidCallback? onClose;
  final String? closeTooltip;
  final EdgeInsets? insetPadding;
  final BoxConstraints? constraints;
  final double? width;
  final double? height;
  final bool expandBody;

  /// Lets naturally sized dialog content scroll within the remaining viewport.
  final bool constrainBody;
  final EdgeInsetsGeometry? headerPadding;
  final EdgeInsetsGeometry? bodyPadding;
  final EdgeInsetsGeometry? footerPadding;
  final TextStyle? titleTextStyle;
  final int? titleMaxLines;
  final TextStyle? subtitleTextStyle;
  final bool centerInViewport;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fullscreen = !centerInViewport && borderRadius == BorderRadius.zero;
    final mobileHeader = fullscreen && context.usesMobileNavigation;
    // Full-window macOS routes share the native title bar with the window
    // controls. Match the shell's 90-point reserved leading region, including
    // when controls reappear on hover in full screen.
    final resolvedHeaderPadding =
        (headerPadding ??
                EdgeInsets.only(
                  left: theme.spacing.lg,
                  top: theme.spacing.md,
                  right: theme.spacing.lg,
                  bottom: theme.spacing.sm,
                ))
            .resolve(Directionality.of(context));
    final safeHeaderPadding =
        fullscreen && Theme.of(context).platform == TargetPlatform.macOS
        ? resolvedHeaderPadding.copyWith(
            left: resolvedHeaderPadding.left < 90
                ? 90
                : resolvedHeaderPadding.left,
          )
        : resolvedHeaderPadding;
    final header = mobileHeader
        ? AppMobileHeader(
            title: title,
            subtitle: subtitle,
            leading: leading,
            actions: [
              ...actions,
              if (onClose != null)
                IconButton(
                  tooltip: closeTooltip ?? context.l10n.closeDialog,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          )
        : Padding(
            padding: safeHeaderPadding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (leading != null) ...[
                  leading!,
                  SizedBox(width: theme.spacing.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines:
                            titleMaxLines ??
                            (context.usesTouchControlDensity ? 2 : null),
                        overflow:
                            titleMaxLines != null ||
                                context.usesTouchControlDensity
                            ? TextOverflow.ellipsis
                            : null,
                        style:
                            titleTextStyle ??
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: theme.textPrimary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0,
                            ),
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: theme.spacing.xs),
                        Text(
                          subtitle!,
                          style:
                              subtitleTextStyle ??
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: theme.textSubtle,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                for (var index = 0; index < actions.length; index++) ...[
                  if (index > 0) SizedBox(width: theme.spacing.xs),
                  actions[index],
                ],
                if (actions.isNotEmpty && onClose != null)
                  SizedBox(width: theme.spacing.xs),
                if (onClose != null)
                  AppActionButton(
                    tooltip: closeTooltip ?? context.l10n.closeDialog,
                    tone: AppActionTone.ghost,
                    size: AppActionSize.dense,
                    onPressed: onClose,
                    icon: Icons.close_rounded,
                  ),
              ],
            ),
          );

    final paddedBody = Padding(
      padding:
          bodyPadding ??
          EdgeInsets.only(
            left: theme.spacing.xl,
            top: theme.spacing.md,
            right: theme.spacing.xl,
            bottom: theme.spacing.md,
          ),
      child: body,
    );

    final paddedFooter = footer == null
        ? null
        : Padding(
            padding:
                footerPadding ??
                EdgeInsets.only(
                  left: theme.spacing.xl,
                  top: theme.spacing.md,
                  right: theme.spacing.xl,
                  bottom: theme.spacing.md,
                ),
            child: footer,
          );

    Widget contents = Column(
      mainAxisSize: height == null ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: context.usesAppleGroups
              ? context.groupedBackground
              : theme.panelElevated,
          child: header,
        ),
        if (!mobileHeader) const Divider(height: 1),
        if (expandBody)
          Expanded(child: paddedBody)
        else if (constrainBody)
          Flexible(fit: FlexFit.loose, child: paddedBody)
        else
          paddedBody,
        if (paddedFooter != null) ...[
          if (!context.usesAppleGroups) Divider(height: 1, color: theme.border),
          Material(
            color: context.usesAppleGroups
                ? context.groupedBackground
                : theme.panelElevated,
            child: paddedFooter,
          ),
        ],
      ],
    );

    if (width != null || height != null) {
      contents = SizedBox(width: width, height: height, child: contents);
    }

    final panel = Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: constraints ?? const BoxConstraints(maxWidth: 720),
        child: AppPanel(
          tone: fullscreen ? AppPanelTone.panel : AppPanelTone.elevated,
          shadow: !fullscreen,
          clipBehavior: Clip.antiAlias,
          border: fullscreen ? const Border() : null,
          borderRadius: borderRadius ?? BorderRadius.circular(theme.radius.xl),
          child: context.usesAppleGroups
              ? Material(color: context.groupedBackground, child: contents)
              : contents,
        ),
      ),
    );

    final resolvedInsetPadding =
        insetPadding ??
        EdgeInsets.symmetric(
          horizontal: theme.spacing.xxl,
          vertical: theme.spacing.xxl,
        );
    final viewportPadding = resolvedInsetPadding.add(
      MediaQuery.viewInsetsOf(context),
    );
    final positionedPanel = AnimatedPadding(
      onEnd: () async {
        if (!context.mounted || MediaQuery.viewInsetsOf(context).bottom <= 0) {
          return;
        }
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused == null) return;
        BuildContext target = focused;
        focused.visitAncestorElements((element) {
          if (element.widget is TextField) {
            target = element;
            return false;
          }
          return true;
        });
        await Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      },
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 100),
      curve: Curves.decelerate,
      padding: viewportPadding,
      child: centerInViewport ? Center(child: panel) : panel,
    );

    return Semantics(
      role: ui.SemanticsRole.dialog,
      container: true,
      explicitChildNodes: true,
      label: context.l10n.dialogSemantics(title),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape):
              onClose ?? () => Navigator.of(context).maybePop(),
        },
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: fullscreen
              ? Material(
                  // Paint behind the notch and home indicator as well as the
                  // panel; SafeArea only insets interactive content.
                  color: context.usesAppleGroups
                      ? context.groupedBackground
                      : theme.panel,
                  child: SafeArea(child: positionedPanel),
                )
              : SafeArea(child: positionedPanel),
        ),
      ),
    );
  }
}
