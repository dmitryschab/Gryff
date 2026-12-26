import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../words.dart';
import 'order_blocks.dart';

/// What has happened so far, with the time of day.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final events = order.events;
    return OrderBlock(
      title: context.tr('So far', 'Bisher'),
      child: Column(
        children: [
          for (final (i, e) in events.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 14,
                    child: Column(
                      children: [
                        const SizedBox(height: 7),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _dot(e, i == events.length - 1),
                          ),
                        ),
                        if (i < events.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.only(top: 4),
                              color: GColors.line,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: i < events.length - 1 ? 14 : 0),
                      child: Text(_text(context, e), style: GText.body),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(clock(e.at), style: GText.number.secondary(context).copyWith(height: 1.4)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Color _dot(OrderEvent e, bool last) => switch (e.kind) {
    OrderEventKind.declined ||
    OrderEventKind.cancelled ||
    OrderEventKind.courierDeclined ||
    OrderEventKind.alcoholKept => GColors.brick,
    _ => last && order.active ? GColors.cobalt : GColors.ink,
  };

  String _text(BuildContext context, OrderEvent e) {
    final who = e.who ?? '';
    return switch (e.kind) {
      OrderEventKind.placed => context.tr('Order came in', 'Bestellung eingegangen'),
      OrderEventKind.accepted => context.tr('You accepted', 'Du hast angenommen'),
      OrderEventKind.offered => context.tr('You asked $who', 'Du hast $who angefragt'),
      OrderEventKind.courierAccepted => context.tr('$who has accepted', '$who hat angenommen'),
      OrderEventKind.courierDeclined => context.tr('$who has declined', '$who hat abgelehnt'),
      OrderEventKind.ready => context.tr('Food is ready', 'Essen ist fertig'),
      OrderEventKind.courierAtRestaurant => context.tr(
        '$who is at the restaurant',
        '$who ist beim Restaurant',
      ),
      OrderEventKind.pickedUp =>
        order.pickup || who.isEmpty
            ? context.tr('Food handed over', 'Essen übergeben')
            : context.tr('$who has the food', '$who hat das Essen'),
      OrderEventKind.arrived => context.tr('$who is at the door', '$who ist an der Tür'),
      OrderEventKind.alcoholKept => context.tr(
        'No valid ID, the alcohol comes back',
        'Kein gültiger Ausweis, der Alkohol kommt zurück',
      ),
      OrderEventKind.delivered => context.tr('Delivered', 'Geliefert'),
      OrderEventKind.declined => [
        context.tr('You declined', 'Du hast abgelehnt'),
        ?order.endReason?.of(context),
      ].join(': '),
      OrderEventKind.cancelled => context.tr(
        '${shortName(order.customer)} has cancelled',
        '${shortName(order.customer)} hat storniert',
      ),
    };
  }
}
