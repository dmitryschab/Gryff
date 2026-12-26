import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../dispatch/dispatch_sheet.dart';
import '../words.dart';
import 'decline_sheet.dart';
import 'order_items.dart';

/// A new order in the colour of the restaurant: read it, choose the time, accept.
class NewOrderCard extends StatefulWidget {
  const NewOrderCard(this.order, {super.key});

  final Order order;

  @override
  State<NewOrderCard> createState() => _NewOrderCardState();
}

class _NewOrderCardState extends State<NewOrderCard> {
  /// `null` until the operator picks another time than the usual one.
  int? _picked;

  Order get order => widget.order;

  void _accept(int minutes) {
    final store = GryffScope.read(context);
    store.accept(order, minutes);
    final number = order.number;
    // The card is gone once the order is accepted, the page below stays.
    final page = Scaffold.of(context).context;
    GToast.show(
      page,
      context.tr('Order $number is in the kitchen', 'Bestellung $number ist in der Küche'),
      icon: Icons.soup_kitchen_outlined,
      actionLabel: order.pickup ? null : context.tr('Who delivers?', 'Wer liefert?'),
      onAction: () => showDispatch(page, order),
      duration: const Duration(seconds: 5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final usual = (order.prepMinutes / 5).ceil() * 5;
    final minutes = _picked ?? usual;
    final plate = order.lines.map((l) => l.dish.image).nonNulls.firstOrNull;
    final times = {10, 15, 20, 25, 30, usual}.toList()..sort();
    return ClipRRect(
      borderRadius: GRadius.cardAll,
      child: ColoredBox(
        color: r.color,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: GColors.ink),
          child: Stack(
            children: [
              if (plate != null) Positioned(top: -46, right: -46, child: PlateImage(plate, size: 176)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Keeps the head of the card clear of the plate.
                    Padding(
                      padding: EdgeInsets.only(right: plate == null ? 0 : 118),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: plate == null ? 0 : 106),
                        child: _head(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    OrderItems(order, large: true),
                    KitchenNote(order, onPlate: true),
                    const SizedBox(height: 16),
                    _facts(context),
                    const SizedBox(height: 14),
                    Text(context.tr('Ready in', 'Fertig in'), style: GText.smallStrong),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final t in times)
                          GChip('$t', selected: t == minutes, onTap: () => setState(() => _picked = t)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GButton(
                      context.tr(
                        'Accept, ready in $minutes\u00A0min',
                        'Annehmen, fertig in $minutes\u00A0Min.',
                      ),
                      onPressed: () => _accept(minutes),
                    ),
                    Center(
                      child: GTap(
                        onTap: () => showDecline(context, order),
                        builder: (context, pressed) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          child: Text(
                            context.tr('Decline', 'Ablehnen'),
                            style: GText.bodyStrong.tint(GColors.ink.withValues(alpha: pressed ? 0.6 : 1)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _Waiting(order.placedAt),
      const SizedBox(height: 10),
      FitWords(child: Text(shortName(order.customer), style: GText.title)),
      const SizedBox(height: 2),
      Text(orderTitle(context, order), style: GText.body),
    ],
  );

  Widget _facts(BuildContext context) => Column(
    children: [
      if (order.pickup)
        _Fact(Icons.storefront_rounded, context.tr('Picks it up here', 'Holt selbst ab'))
      else
        _Fact(Icons.place_outlined, streetOf(order.place), distanceOf(order)),
      _Fact(
        order.pay == PayWith.cash ? Icons.payments_outlined : Icons.check_circle_outline_rounded,
        payText(context, order),
        chf(order.total),
      ),
    ],
  );
}

/// How long the customer has been waiting for an answer.
class _Waiting extends StatelessWidget {
  const _Waiting(this.since);

  final DateTime since;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
    decoration: BoxDecoration(color: GColors.ink, borderRadius: BorderRadius.circular(GRadius.round)),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule_rounded, size: 18, color: GColors.paper),
          const SizedBox(width: 6),
          Beat(
            builder: (context, now) {
              final waited = now.difference(since).inMinutes;
              return Text(
                waited < 1
                    ? context.tr('Just came in', 'Gerade eben')
                    : context.tr('Waiting $waited min', 'Wartet $waited Min.'),
                style: GText.bodyStrong.onInk,
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, [this.value]);

  final IconData icon;
  final String text;
  final String? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: GText.body)),
        if (value != null) ...[
          const SizedBox(width: 12),
          Text(value!, style: GText.number.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
        ],
      ],
    ),
  );
}
