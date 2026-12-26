import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';

/// The customer's door: a black disc with a point below it.
MapPin homePin(LatLng at) => MapPin(
  point: at,
  size: const Size(48, 58),
  child: const PinShape(
    color: GColors.ink,
    child: Icon(Icons.home_rounded, color: GColors.paper, size: 26),
  ),
);

/// A restaurant: one of its plates on its colour.
MapPin restaurantPin(Restaurant r) => MapPin(
  point: r.position,
  size: const Size(56, 66),
  child: PinShape(
    color: r.color,
    child: PlateImage(r.heroPlates.firstOrNull, size: 46),
  ),
);

/// A disc that points at its place with a small tip.
class PinShape extends StatelessWidget {
  const PinShape({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PinPainter(color),
    child: LayoutBuilder(
      builder: (context, box) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox.square(
          dimension: box.maxWidth,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final shape = Path.combine(
      PathOperation.union,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()
        ..moveTo(r - 9, size.width - 5)
        ..lineTo(r, size.height)
        ..lineTo(r + 9, size.width - 5)
        ..close(),
    );
    canvas
      ..drawShadow(shape, GColors.ink, 3, false)
      ..drawPath(shape, Paint()..color = GColors.paper)
      ..drawCircle(c, r - 2.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.color != color;
}
