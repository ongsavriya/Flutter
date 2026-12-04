import 'package:flutter/material.dart';

class DottedBackground extends StatelessWidget {
  final Widget child;
  final Color? backgroundColor;
  final Color dotColor;
  final double dotRadius;
  final double spacing;

  const DottedBackground({
    super.key,
    required this.child,
    this.backgroundColor,
    this.dotColor = const Color(0xFF283A30),
    this.dotRadius = 1.6,
    this.spacing = 22.0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      height: double.infinity,
      color:
          backgroundColor ??
          (isDark
              ? const Color(0xFF121A15)
              : Theme.of(context).scaffoldBackgroundColor),
      child: CustomPaint(
        painter: _DotPatternPainter(
          color: isDark
              ? const Color(0xFFEAF1EC).withValues(alpha: 0.10)
              : dotColor.withValues(alpha: 0.10),
          radius: dotRadius,
          spacing: spacing,
        ),
        child: child,
      ),
    );
  }
}

class _DotPatternPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double spacing;

  const _DotPatternPainter({
    required this.color,
    required this.radius,
    required this.spacing,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (double y = spacing / 2; y < size.height; y += spacing) {
      final rowOffset = ((y ~/ spacing) % 2 == 0) ? 0.0 : spacing / 2;
      for (double x = (spacing / 2) + rowOffset; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotPatternPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.spacing != spacing;
  }
}
