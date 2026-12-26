import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';

MapPin restaurantPin(Restaurant r, {double size = 44}) => MapPin(
  point: r.position,
  size: Size.square(size),
  alignment: Alignment.center,
  child: _Dot(icon: Icons.storefront_rounded, fill: r.color, ink: GColors.ink),
);

MapPin customerPin(LatLng point, {double size = 44}) => MapPin(
  point: point,
  size: Size.square(size),
  alignment: Alignment.center,
  child: const _Dot(icon: Icons.home_rounded, fill: GColors.ink, ink: GColors.paper),
);

class _Dot extends StatelessWidget {
  const _Dot({required this.icon, required this.fill, required this.ink});

  final IconData icon;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: fill,
      shape: BoxShape.circle,
      border: Border.all(color: GColors.paper, width: 3),
      boxShadow: GShadow.float,
    ),
    child: LayoutBuilder(
      builder: (context, box) => Icon(icon, size: box.maxWidth * 0.58, color: ink),
    ),
  );
}
