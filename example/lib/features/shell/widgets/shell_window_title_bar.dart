import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../ui/app_ui.dart';
import '../window_bridge.dart';
import 'shell_action_buttons.dart';

class ShellWindowTitleBar extends StatefulWidget {
  const ShellWindowTitleBar({
    super.key,
    required this.height,
    required this.sidebarOpen,
    required this.sidebarWidth,
    required this.onToggleSidebar,
    required this.palette,
    required this.hoverBackgroundColor,
    required this.mutedTextColor,
    required this.backgroundColor,
    required this.terminalBackgroundColor,
    required this.onShowCommandMenu,
    required this.tabPerimeterVerticalInset,
    this.aiAction,
    this.tabs,
    this.readTabStripDragGap,
  });

  final bool sidebarOpen;
  final double sidebarWidth;
  final VoidCallback? onToggleSidebar;
  final double height;
  final AppThemeTokens palette;
  final Color hoverBackgroundColor;
  final Color mutedTextColor;
  final Color backgroundColor;
  final Color terminalBackgroundColor;
  final VoidCallback? onShowCommandMenu;
  final double tabPerimeterVerticalInset;
  final Widget? aiAction;
  final Widget? tabs;
  final Rect? Function()? readTabStripDragGap;

  @override
  State<ShellWindowTitleBar> createState() => _ShellWindowTitleBarState();
}

class _ShellWindowTitleBarState extends State<ShellWindowTitleBar> {
  final GlobalKey _boundsKey = GlobalKey();
  final GlobalKey _titleKey = GlobalKey();
  final GlobalKey _tabsSlotKey = GlobalKey();
  final GlobalKey _trailingGapKey = GlobalKey();
  final GlobalKey _sidebarModeKey = GlobalKey();
  bool _layoutScheduled = false;
  String? _lastLayout;

  @override
  void initState() {
    super.initState();
    _syncNativeControls();
  }

  @override
  void didUpdateWidget(ShellWindowTitleBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Session restoration and the AI action can change the occupied area
    // without changing the window or sidebar size. Revoke the old gaps first.
    _syncNativeControls();
  }

  void _syncNativeControls() {
    // Until the new layout is measured, no Flutter control is a drag region.
    unawaited(
      WindowBridge.setTitleBarLayout(
        sidebarWidth: widget.sidebarOpen ? widget.sidebarWidth : null,
        height: widget.height,
        draggableRegions: const [],
      ),
    );
    _lastLayout = null;
  }

  void _scheduleNativeLayout() {
    if (_layoutScheduled) return;
    _layoutScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _layoutScheduled = false;
      if (!mounted || defaultTargetPlatform != TargetPlatform.macOS) return;
      Rect? rect(GlobalKey key) {
        final box = key.currentContext?.findRenderObject();
        return box is RenderBox && box.hasSize
            ? box.localToGlobal(Offset.zero) & box.size
            : null;
      }

      final bounds = rect(_boundsKey);
      if (bounds == null) return;
      final tabsRect = widget.tabs == null ? null : rect(_tabsSlotKey);
      final regions = <Rect>[
        // Native traffic lights are excluded again by their actual NSRects.
        Rect.fromLTWH(bounds.left, bounds.top, 90, bounds.height),
        if (widget.tabs == null)
          if (rect(_titleKey) case final Rect title) title,
        // Top and bottom strips surrounding the tab capsule height remain
        // continuous native window-drag regions even when tabs fill the bar.
        if (tabsRect != null) ...[
          if (tabsRect.top > bounds.top && tabsRect.right > bounds.left + 90)
            Rect.fromLTWH(
              bounds.left + 90,
              bounds.top,
              tabsRect.right - (bounds.left + 90),
              tabsRect.top - bounds.top,
            ),
          if (bounds.bottom > tabsRect.bottom &&
              tabsRect.right > bounds.left + 90)
            Rect.fromLTWH(
              bounds.left + 90,
              tabsRect.bottom,
              tabsRect.right - (bounds.left + 90),
              bounds.bottom - tabsRect.bottom,
            ),
        ],
        if (rect(_trailingGapKey) case final Rect gap) gap,
        if (widget.readTabStripDragGap?.call() case final Rect gap) gap,
        if (widget.sidebarOpen && bounds.width > widget.sidebarWidth)
          Rect.fromLTWH(
            bounds.left + widget.sidebarWidth,
            bounds.top,
            math.max(
              0,
              (rect(_sidebarModeKey)?.left ?? bounds.right) -
                  bounds.left -
                  widget.sidebarWidth,
            ),
            bounds.height,
          ),
      ];
      final layout = '${widget.sidebarWidth}:${widget.height}:$regions';
      if (_lastLayout == layout) return;
      _lastLayout = layout;
      unawaited(
        WindowBridge.setTitleBarLayout(
          sidebarWidth: widget.sidebarOpen ? widget.sidebarWidth : null,
          height: widget.height,
          draggableRegions: regions,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    _scheduleNativeLayout();
    final leadingInset = defaultTargetPlatform == TargetPlatform.macOS
        ? 90.0
        : widget.palette.spacing.xl;
    final buttonExtent = defaultTargetPlatform == TargetPlatform.iOS
        ? 44.0
        : 28.0;
    final bar = SizedBox(
      key: _boundsKey,
      height: widget.height,
      child: ColoredBox(
        color: widget.sidebarOpen
            ? widget.terminalBackgroundColor
            : widget.backgroundColor,
        child: Stack(
          children: [
            const Positioned.fill(
              child: _WindowDragHandle(
                key: Key('shell-window-drag-leading'),
                child: SizedBox.expand(),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: widget.sidebarOpen
                    ? widget.sidebarWidth
                    : double.infinity,
                height: widget.height,
                child: ColoredBox(
                  key: const Key('shell-chrome-title-surface'),
                  color: widget.sidebarOpen
                      ? Theme.of(context).colorScheme.surfaceContainerLow
                      : widget.backgroundColor,
                  child: Padding(
                    padding: EdgeInsets.only(left: leadingInset, right: 12),
                    child: Row(
                      children: [
                        if (widget.onToggleSidebar != null)
                          SizedBox.square(
                            dimension: buttonExtent,
                            child: buildChromeIconButton(
                              key: const Key('shell-toggle-sidebar'),
                              tooltip: widget.sidebarOpen
                                  ? context.l10n.switchToTopTabs
                                  : context.l10n.switchToSidebarTabs,
                              onPressed: widget.onToggleSidebar,
                              iconSize: 18,
                              hoverBackgroundColor: widget.hoverBackgroundColor,
                              icon: AppTabLayoutIcon(
                                layout: widget.sidebarOpen
                                    ? AppTabLayout.top
                                    : AppTabLayout.sidebar,
                                color: widget.mutedTextColor,
                              ),
                            ),
                          )
                        else
                          SizedBox(width: buttonExtent),
                        Expanded(
                          child: widget.tabs != null
                              ? Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: widget.tabPerimeterVerticalInset,
                                  ),
                                  child: KeyedSubtree(
                                    key: _tabsSlotKey,
                                    child: widget.tabs!,
                                  ),
                                )
                              : Center(
                                  key: _titleKey,
                                  child: Text(
                                    context.l10n.appTitle,
                                    key: const Key('shell-chrome-window-title'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: widget.palette.textPrimary,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                        ),
                        if (widget.tabs != null)
                          SizedBox(
                            key: _trailingGapKey,
                            width: 16,
                            height: double.infinity,
                          ),
                        if (widget.aiAction != null && !widget.sidebarOpen)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: widget.sidebarOpen
                                  ? math.max(
                                      44,
                                      widget.sidebarWidth -
                                          leadingInset -
                                          12 -
                                          buttonExtent * 2 -
                                          44,
                                    )
                                  : double.infinity,
                            ),
                            child: widget.aiAction,
                          ),
                        if (widget.onShowCommandMenu != null)
                          SizedBox.square(
                            dimension: buttonExtent,
                            child: TextFieldTapRegion(
                              child: buildChromeIconButton(
                                key: const Key('shell-chrome-menu'),
                                tooltip: context.l10n.openCommandPalette,
                                onPressed: widget.onShowCommandMenu,
                                iconSize: 18,
                                hoverBackgroundColor:
                                    widget.hoverBackgroundColor,
                                icon: Icon(
                                  AppIcons.commandPanel,
                                  color: widget.mutedTextColor,
                                ),
                              ),
                            ),
                          )
                        else
                          SizedBox(width: buttonExtent),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.sidebarOpen && widget.aiAction != null)
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(key: _sidebarModeKey, child: widget.aiAction),
              ),
          ],
        ),
      ),
    );
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleNativeLayout();
        return false;
      },
      child: SizeChangedLayoutNotifier(child: bar),
    );
  }
}

class _WindowDragHandle extends StatelessWidget {
  const _WindowDragHandle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
