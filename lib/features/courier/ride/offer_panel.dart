import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/road_layout.dart';
import '../parts/words.dart';

/// A question with a time limit. Yes and no weigh the same.
class OfferPanel extends StatelessWidget {
  const OfferPanel({
    super.key,
    required this.order,
    required this.courier,
    required this.onAccept,
    required this.onDecline,
  });

  final Order order;
  final Courier courier;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final restaurant = store.restaurant(order.restaurantId);
    final company = store.partner(courier.partnerId);
    final toRestaurant = store.metersBetween(courier.positionAt(store.now()), restaurant.position);
    final minutes = minutesLabel(context, store.rideToRestaurant(order, courier));
    final street = streetOf(order.place);
    return StepPanel(
      header: _Head(
        color: restaurant.color,
        headline: company == null
            ? context.tr('Can you take a delivery?', 'Kannst du eine Lieferung übernehmen?')
            : context.tr(
                '${company.name} has a delivery for you',
                '${company.name} hat eine Lieferung für dich',
              ),
        name: restaurant.name,
        ring: CountdownRing(
          key: ValueKey(order.offerUntil),
          deadline: order.offerUntil!,
          total: GryffStore.offerTime,
          size: 84,
        ),
      ),
      action: TwoButtons(
        GButton(
          context.tr('Decline', 'Ablehnen'),
          size: GButtonSize.large,
          kind: GButtonKind.outline,
          onPressed: onDecline,
        ),
        GButton(context.tr('Accept', 'Annehmen'), size: GButtonSize.large, onPressed: onAccept),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Leg(
            icon: Icons.storefront_rounded,
            big: minutes,
            text: context.tr(
              '${metersLabel(toRestaurant)} to ${restaurant.name}',
              '${metersLabel(toRestaurant)} bis ${restaurant.name}',
            ),
          ),
          const SizedBox(height: GSpace.m),
          _Leg(
            icon: Icons.home_rounded,
            big: metersLabel(order.meters),
            text: context.tr(
              'on to $street, ${districtOf(order.place)}',
              'weiter ${zurStrasse(street)}, ${districtOf(order.place)}',
            ),
          ),
          const SizedBox(height: GSpace.l),
          OfferFacts(order),
        ],
      ),
    );
  }
}

/// The restaurant in its colour, and the clock.
class _Head extends StatelessWidget {
  const _Head({required this.color, required this.headline, required this.name, required this.ring});

  final Color color;
  final String headline;
  final String name;
  final Widget ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: color,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline, style: GText.bodyStrong.onPlate),
                const SizedBox(height: GSpace.xs),
                FitWords(child: Text(name, style: GText.display.onPlate)),
              ],
            ),
          ),
          const SizedBox(width: GSpace.m),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: const BoxDecoration(color: GColors.night, shape: BoxShape.circle),
            child: ring,
          ),
        ],
      ),
    );
  }
}

/// One part of the way: a big number and where it leads.
class _Leg extends StatelessWidget {
  const _Leg({required this.icon, required this.big, required this.text});

  final IconData icon;
  final String big;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MergeSemantics(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: p.fill, shape: BoxShape.circle),
            child: Icon(icon, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(big, style: GText.title.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                Text(text, style: GText.body.copyWith(color: p.secondary, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Everything else worth knowing before saying yes.
class OfferFacts extends StatelessWidget {
  const OfferFacts(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: GSpace.s,
      runSpacing: GSpace.s,
      children: [
        _Fact(Icons.shopping_bag_outlined, itemsLabel(context, order.itemCount)),
        if (order.tip > 0)
          _Fact(
            Icons.volunteer_activism_outlined,
            context.tr('${chf(order.tip)} tip', '${chf(order.tip)} Trinkgeld'),
            gold: true,
          ),
        if (order.pay == PayWith.cash)
          _Fact(Icons.payments_outlined, context.tr('Customer pays cash', 'Barzahlung')),
        if (order.minAge > 0)
          _Fact(
            Icons.badge_outlined,
            context.tr('Check ID, from ${order.minAge}', 'Ausweis prüfen, ab ${order.minAge}'),
          ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, {this.gold = false});

  final IconData icon;
  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = gold ? GColors.ink : p.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: gold ? GColors.gold : p.fill,
        borderRadius: BorderRadius.circular(GRadius.round),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text, style: GText.number.copyWith(color: ink)),
          ),
        ],
      ),
    );
  }
}
