import 'package:flutter/material.dart';

/// A subdued edge indicates horizontally scrollable controls. The end becomes
/// opaque once the final item is visible, so its label is never permanently dim.
class AppScrollEdgeFade extends StatefulWidget {
  const AppScrollEdgeFade({required this.child, super.key});
  final Widget child;
  @override
  State<AppScrollEdgeFade> createState() => _AppScrollEdgeFadeState();
}

class _AppScrollEdgeFadeState extends State<AppScrollEdgeFade> {
  bool _start = false;
  bool _end = false;
  bool _update(ScrollMetrics metrics) {
    if (metrics.axis != Axis.horizontal) return false;
    final start = metrics.extentBefore > .5;
    final end = metrics.extentAfter > .5;
    if (_start != start || _end != end) {
      setState(() {
        _start = start;
        _end = end;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final opaque = Theme.of(context).colorScheme.onSurface.withValues(alpha: 1);
    final faded = opaque.withValues(alpha: .15);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _update(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _update(n.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              if (_start) faded else opaque,
              opaque,
              opaque,
              if (_end) faded else opaque,
            ],
            stops: const [0, .04, .96, 1],
          ).createShader(bounds),
          child: widget.child,
        ),
      ),
    );
  }
}
