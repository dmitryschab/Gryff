import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/words.dart';
import '../profile/profile_page.dart';

/// A driver on a delivery, with the minutes left of this part.
class JobRow extends StatelessWidget {
  const JobRow({
    super.key,
    required this.order,
    required this.driver,
    required this.focused,
    required this.onTap,
  });

  final Order order;
  final Courier driver;
  final bool focused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final restaurant = GryffScope.of(context).restaurant(order.restaurantId);
    final street = streetOf(order.place);
    final state = switch (order.courierState) {
      CourierState.offered => context.tr('Has not answered yet', 'Noch keine Antwort'),
      CourierState.toRestaurant => context.tr(
        'On the way to ${restaurant.name}',
        'Unterwegs zu ${restaurant.name}',
      ),
      CourierState.atRestaurant => context.tr(
        'Waiting at ${restaurant.name}',
        'Wartet bei ${restaurant.name}',
      ),
      CourierState.toCustomer => context.tr('On the way to $street', 'Unterwegs ${zurStrasse(street)}'),
      _ => context.tr('At the door, $street', 'An der Tür, $street'),
    };
    return ColoredBox(
      color: focused ? context.palette.accentSoft : Colors.transparent,
      child: Beat(
        builder: (context, now) => GRow(
          lead: PersonBadge(driver.name, color: driver.color),
          title: driver.name,
          subtitle: context.tr('$state, order ${order.number}', '$state, Bestellung ${order.number}'),
          trailing: driver.ride == null
              ? const SizedBox.shrink()
              : Text(minutesLabel(context, driver.ride!.nominalLeft(now)), style: GText.heading),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Somebody of the company: free, on a delivery or off duty, and the hours.
class DriverRow extends StatelessWidget {
  const DriverRow({super.key, required this.driver, required this.focused, required this.onTap});

  final Courier driver;
  final bool focused;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: focused ? context.palette.accentSoft : Colors.transparent,
      child: Beat(
        builder: (context, now) => GRow(
          lead: PersonBadge(driver.name, color: driver.color),
          title: driver.name,
          subtitle: workedLine(context, driver, now),
          trailing: DutyTag(driver),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// "2 h 10 min of 9 h", the limit only for cars.
String workedLine(BuildContext context, Courier c, DateTime now) {
  final worked = c.workedAt(now);
  if (worked.inMinutes == 0) return context.tr('Not on duty today yet', 'Heute noch nicht im Dienst');
  final hours = hoursLabel(context, worked);
  if (!c.vehicle.isCar) return context.tr('$hours today', 'Heute $hours');
  final limit = hoursLabel(context, DriveLimitBar.limit);
  return context.tr('$hours of $limit today', 'Heute $hours von $limit');
}

class DutyTag extends StatelessWidget {
  const DutyTag(this.driver, {super.key});

  final Courier driver;

  @override
  Widget build(BuildContext context) => driver.free
      ? StatusTag(context.tr('Free', 'Frei'), tone: GTone.good)
      : driver.online
      ? StatusTag(context.tr('Busy', 'Unterwegs'), tone: GTone.info)
      : StatusTag(context.tr('Off duty', 'Nicht im Dienst'));
}
