import 'package:flutter/material.dart';

/// The destination represented by a tab layout switch.
enum AppTabLayout { top, sidebar }

/// A matched pair of window glyphs with horizontal tabs or a left tab list.
class AppTabLayoutIcon extends StatelessWidget {
  const AppTabLayoutIcon({
    super.key,
    required this.layout,
    this.size = 18,
    this.color,
  });

  final AppTabLayout layout;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _TabLayoutPainter(
        layout,
        color ??
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _TabLayoutPainter extends CustomPainter {
  const _TabLayoutPainter(this.layout, this.color);

  final AppTabLayout layout;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 20, size.height / 20);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1.5, 2.5, 17, 15),
        const Radius.circular(2),
      ),
      paint,
    );
    if (layout == AppTabLayout.top) {
      canvas.drawLine(const Offset(1.5, 7.5), const Offset(18.5, 7.5), paint);
      for (final x in [7.0, 12.0]) {
        canvas.drawLine(Offset(x, 2.5), Offset(x, 7.5), paint);
      }
    } else {
      canvas.drawLine(const Offset(7, 2.5), const Offset(7, 17.5), paint);
      for (final y in [6.0, 9.0, 12.0]) {
        canvas.drawLine(Offset(4, y), Offset(4.6, y), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TabLayoutPainter oldDelegate) =>
      layout != oldDelegate.layout || color != oldDelegate.color;
}
