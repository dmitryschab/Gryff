import 'dart:math' as math;

import '../theme.dart';
import 'material.dart';

/// Räppli, the round paper dots of the Basel carnival, thrown once over
/// [child]. With "reduce motion" they just lie there.
class RaeppliBurst extends StatefulWidget {
  const RaeppliBurst({
    super.key,
    this.child,
    this.count = 140,
    this.origin = const Alignment(0, 0.35),
    this.seed = 4051,
    this.onDone,
  });

  final Widget? child;
  final int count;

  /// Where the hand throws from.
  final Alignment origin;
  final int seed;
  final VoidCallback? onDone;

  @override
  State<RaeppliBurst> createState() => _RaeppliBurstState();
}

class _RaeppliBurstState extends State<RaeppliBurst>
    with SingleTickerProviderStateMixin {
  late final _time =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3200),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone?.call();
      });
  late final List<_Dot> _dots;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final random = math.Random(widget.seed);
    _dots = [for (var i = 0; i < widget.count; i++) _Dot(random)];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!MediaQuery.disableAnimationsOf(context)) _time.forward();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: widget.child == null ? StackFit.expand : StackFit.passthrough,
      children: [
        ?widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: ClipRect(
                child: CustomPaint(
                  painter: _RaeppliPainter(_time, _dots, widget.origin, still),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dot {
  _Dot(math.Random r)
    : color = GColors.plates[r.nextInt(GColors.plates.length)],
      radius = 3.5 + r.nextDouble() * 4.5,
      // Mostly up, spread to both sides.
      angle = -math.pi / 2 + (r.nextDouble() - r.nextDouble()) * 1.15,
      speed = 0.55 + r.nextDouble() * 0.75,
      fall = 0.16 + r.nextDouble() * 0.12,
      spin = 3 + r.nextDouble() * 7,
      phase = r.nextDouble() * 2 * math.pi,
      sway = 6 + r.nextDouble() * 16,
      x = r.nextDouble(),
      y = r.nextDouble();

  final Color color;
  final double radius;
  final double angle;
  final double speed;
  final double fall;
  final double spin;
  final double phase;
  final double sway;

  /// Resting place for the still picture.
  final double x;
  final double y;
}

class _RaeppliPainter extends CustomPainter {
  _RaeppliPainter(this.time, this.dots, this.origin, this.still)
    : super(repaint: time);

  final Animation<double> time;
  final List<_Dot> dots;
  final Alignment origin;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    if (still) {
      for (final d in dots.take(dots.length ~/ 2)) {
        // Only at the top and bottom, so no text is covered.
        final y = d.y < 0.5 ? d.y * 0.3 : 1 - (1 - d.y) * 0.3;
        canvas.drawCircle(
          Offset(d.x * size.width, y * size.height),
          d.radius,
          paint..color = d.color,
        );
      }
      return;
    }
    final t = time.value * 3.2;
    if (t <= 0 || time.value >= 1) return;
    final from = origin.alongSize(size);
    final fade = ((1 - time.value) / 0.2).clamp(0.0, 1.0);
    for (final d in dots) {
      // Paper is light: a fast start that the air stops, then a slow fall.
      final flight = d.speed * size.height * (1 - math.exp(-3.4 * t)) * 0.72;
      final x =
          from.dx +
          math.cos(d.angle) * flight * 0.62 +
          math.sin(d.phase + t * 2.4) * d.sway * math.min(t, 1);
      final y =
          from.dy +
          math.sin(d.angle) * flight +
          d.fall * size.height * t * t * 0.62;
      if (y > size.height + 12) continue;
      final flip = math.cos(d.phase + t * d.spin).abs();
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(d.phase);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: d.radius * 2,
          height: d.radius * 2 * (0.25 + 0.75 * flip),
        ),
        paint..color = d.color.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RaeppliPainter old) =>
      old.still != still || old.origin != origin;
}
