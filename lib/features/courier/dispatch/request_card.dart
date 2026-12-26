import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/words.dart';

/// One restaurant asks. The company says yes or no.
class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.order, required this.onAccept, required this.onDecline});

  final Order order;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final restaurant = store.restaurant(order.restaurantId);
    return GCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: restaurant.color,
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Order ${order.number}', 'Bestellung ${order.number}'),
                        style: GText.smallStrong.onPlate,
                      ),
                      FitWords(child: Text(restaurant.name, style: GText.title.onPlate)),
                      Text(restaurant.district, style: GText.small.onPlate),
                    ],
                  ),
                ),
                const SizedBox(width: GSpace.m),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(color: GColors.night, shape: BoxShape.circle),
                  child: CountdownRing(
                    key: ValueKey(order.offerUntil),
                    deadline: order.offerUntil!,
                    total: GryffStore.offerTime,
                    size: 60,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(GSpace.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RequestFacts(order),
                const SizedBox(height: GSpace.l),
                GButton(
                  context.tr('Accept, choose a driver', 'Annehmen und Person wählen'),
                  onPressed: onAccept,
                ),
                const SizedBox(height: GSpace.s),
                GButton(context.tr('Decline', 'Ablehnen'), kind: GButtonKind.outline, onPressed: onDecline),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RequestFacts extends StatelessWidget {
  const RequestFacts(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final price = Pricing.partnerPrice(order.meters);
    final zone = GryffScope.read(context).touchesCarFreeZone(order);
    Widget fact(IconData icon, String text, {TextStyle style = GText.body}) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: p.secondary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: style)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fact(
          Icons.sell_outlined,
          context.tr('${chf(price)}, fixed price', '${chf(price)}, Fixpreis'),
          style: GText.heading,
        ),
        Beat(
          builder: (context, now) {
            final left = minutesLabel(context, order.cookLeftAt(now));
            return fact(
              Icons.soup_kitchen_outlined,
              order.kitchen == KitchenState.cooking
                  ? context.tr('Food ready in $left', 'Essen fertig in $left')
                  : context.tr('Food is ready', 'Essen ist fertig'),
            );
          },
        ),
        fact(
          Icons.route_outlined,
          context.tr(
            '${metersLabel(order.meters)} to ${streetOf(order.place)}, ${districtOf(order.place)}',
            '${metersLabel(order.meters)} ${zurStrasse(streetOf(order.place))}, ${districtOf(order.place)}',
          ),
        ),
        fact(
          Icons.shopping_bag_outlined,
          [
            itemsLabel(context, order.itemCount),
            if (order.minAge > 0)
              context.tr('check ID, ${order.minAge}+', 'Ausweis prüfen ab ${order.minAge}'),
            if (order.pay == PayWith.cash) context.tr('customer pays cash', 'Zahlung bar'),
          ].join(', '),
        ),
        fact(
          zone ? Icons.do_not_disturb_on_outlined : Icons.directions_car_outlined,
          zone
              ? context.tr(
                  'Car-free inner city. Cars and scooters only Monday to Saturday from 5 to 11 am. A bike can always go.',
                  'Autofreie Innenstadt. Autos und Roller nur Montag bis Samstag von 5 bis 11 Uhr. Mit dem Velo geht es immer.',
                )
              : context.tr('Any vehicle can get there', 'Mit jedem Fahrzeug erreichbar'),
        ),
      ],
    );
  }
}
