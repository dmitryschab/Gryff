import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../widgets/note_box.dart';
import '../words.dart';

/// Who delivers this order and where they are, in words.
class CourierLine extends StatelessWidget {
  const CourierLine(this.order, {super.key, this.framed = true});

  final Order order;

  /// On its own soft background.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    if (order.needsCourier) {
      final refused = lastRefusal(order);
      if (refused == null) return const SizedBox.shrink();
      return NoteBox(
        context.tr(
          '$refused has declined. Choose someone else.',
          '$refused hat abgelehnt. Wähle jemand anderen.',
        ),
        icon: Icons.replay_rounded,
        tone: GTone.waiting,
        style: GText.smallStrong,
      );
    }
    final who = whoDelivers(context, store, order);
    final asked = order.courierState == CourierState.offered;
    return Container(
      padding: framed ? const EdgeInsets.fromLTRB(12, 10, 12, 10) : EdgeInsets.zero,
      decoration: framed
          ? BoxDecoration(
              color: asked ? GColors.goldSoft : GColors.mist,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
            )
          : null,
      child: Row(
        children: [
          _face(store),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asked ? context.tr('Waiting for $who', 'Warten auf $who') : who,
                  style: GText.bodyStrong,
                ),
                Beat(builder: (context, now) => Text(_where(context, store, now), style: GText.small)),
              ],
            ),
          ),
          if (asked)
            GTextAction(
              context.tr('Take back', 'Zurückziehen'),
              onTap: () => GryffScope.read(context).releaseCourier(order),
              alignment: Alignment.centerRight,
            ),
        ],
      ),
    );
  }

  Widget _face(GryffStore store) {
    final person = store.courierOf(order);
    final company = store.partnerOf(order);
    if (company != null && (person == null || order.courierState == CourierState.offered)) {
      return PersonBadge(company.name, color: company.color, size: 44);
    }
    return PersonBadge(
      person?.name ?? '?',
      color: person?.color ?? GColors.sky,
      vehicle: person?.vehicle.name,
      size: 44,
    );
  }

  String _where(BuildContext context, GryffStore store, DateTime now) {
    final left = tight(minutesLabel(context, store.rideOf(order)?.nominalLeft(now) ?? Duration.zero));
    switch (order.courierState) {
      case CourierState.offered:
        final seconds = order.offerUntil!.difference(now).inSeconds.clamp(0, 99);
        return context.tr('$seconds s left to answer', 'Noch $seconds s Zeit zum Antworten');
      case CourierState.toRestaurant:
        return context.tr('With you in $left', 'In $left bei dir');
      case CourierState.atRestaurant:
        return order.kitchen == KitchenState.ready
            ? context.tr('Is here and takes the bag', 'Ist da und nimmt die Tasche')
            : context.tr('Is here and waits for the food', 'Ist da und wartet auf das Essen');
      case CourierState.toCustomer:
        return context.tr('On the way to the customer, $left', 'Unterwegs zum Gast, noch $left');
      case CourierState.atCustomer:
        return context.tr('At the customer\'s door', 'Beim Gast an der Tür');
      default:
        return context.tr('Delivered', 'Geliefert');
    }
  }
}

/// Takes an accepted job back. An open question needs no confirmation.
Future<void> takeBack(BuildContext context, Order order) async {
  final store = GryffScope.read(context);
  final who = whoDelivers(context, store, order);
  final sure = await showGDialog(
    context,
    title: context.tr('Take the job back?', 'Auftrag zurückziehen?'),
    message: context.tr(
      '$who is told at once. After that the order needs somebody else.',
      '$who erfährt es sofort. Danach braucht die Bestellung jemand anderen.',
    ),
    confirmLabel: context.tr('Take back', 'Zurückziehen'),
    danger: true,
  );
  if (sure) store.releaseCourier(order);
}
