import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';

/// Text sizes for a phone on a handlebar. Larger than anything in the kit.
abstract final class RoadText {
  static final huge = GText.bigNumber.copyWith(fontSize: 96, letterSpacing: -4, height: 0.95);
  static final large = GText.bigNumber.copyWith(fontSize: 52, letterSpacing: -2);
}

/// Colour of the restaurant or the company somebody works for.
Color employerColor(GryffStore store, Courier c) =>
    store.partner(c.partnerId)?.color ?? store.restaurant(c.restaurantId!).color;

/// A dish of the restaurant on a disc in its plate colour.
class RestaurantMark extends StatelessWidget {
  const RestaurantMark(this.restaurant, {super.key, this.size = 48});

  final Restaurant restaurant;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.09),
    decoration: BoxDecoration(color: restaurant.color, shape: BoxShape.circle),
    child: PlateImage(restaurant.heroPlates.firstOrNull, size: size * 0.82),
  );
}

/// Who pays the wage: initials of the company, or the plate of the restaurant.
class EmployerMark extends StatelessWidget {
  const EmployerMark(this.courier, {super.key, this.size = 48});

  final Courier courier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final company = store.partner(courier.partnerId);
    return company == null
        ? RestaurantMark(store.restaurant(courier.restaurantId!), size: size)
        : PersonBadge(company.name, color: company.color, size: size);
  }
}

/// A vehicle seen from above, nose up.
class VehicleSprite extends StatelessWidget {
  const VehicleSprite(this.vehicle, {super.key, this.size = 56});

  final Vehicle vehicle;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    vehicle.asset,
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => Container(
      margin: EdgeInsets.all(size * 0.12),
      decoration: const BoxDecoration(color: GColors.paper, shape: BoxShape.circle),
      child: Icon(vehicleIcon(vehicle.name), size: size * 0.5, color: GColors.ink),
    ),
  );
}
