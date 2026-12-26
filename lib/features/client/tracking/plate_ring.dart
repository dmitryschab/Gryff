import 'dart:math' as math;

import '../../../ui/kit.dart';

/// A plate whose rim fills up while the food is cooking.
class PlateRing extends StatelessWidget {
  const PlateRing({
    super.key,
    required this.image,
    required this.size,
    required this.share,
    this.color = GColors.ink,
  });

  final String? image;
  final double size;

  /// 0 to 1.
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final line = size * 0.045;
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 500),
        builder: (context, value, child) => CustomPaint(
          painter: _RingPainter(value, line, color),
          child: child,
        ),
        child: Center(child: PlateImage(image, size: size - line * 3.4)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.share, this.width, this.color);

  final double share;
  final double width;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.16);
    canvas.drawOval(rect, paint);
    if (share <= 0) return;
    // Starts at the left, the side that is always on the screen.
    canvas.drawArc(
      rect,
      math.pi * 0.62,
      2 * math.pi * share,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.share != share || old.color != color;
}
