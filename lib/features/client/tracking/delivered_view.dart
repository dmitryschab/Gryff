import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../orders/order_lines.dart';
import '../orders/order_page.dart';
import 'stars.dart';

/// The food is there: Räppli once, a thank-you and two questions.
class DeliveredView extends StatefulWidget {
  const DeliveredView(this.order, {super.key});

  final Order order;

  @override
  State<DeliveredView> createState() => _DeliveredViewState();
}

class _DeliveredViewState extends State<DeliveredView> {
  Order get order => widget.order;

  /// The food can arrive while another role is on screen. The Räppli wait
  /// until somebody sees them.
  bool _seen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = _seen || TickerMode.valuesOf(context).enabled;
  }

  @override
  void initState() {
    super.initState();
    final store = GryffScope.read(context);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => store.update(() => store.thanked.add(order.id)),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      _content(context),
      if (_seen)
        const Positioned.fill(child: RaeppliBurst(origin: Alignment(0, -0.35))),
    ],
  );

  Widget _content(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final media = MediaQuery.of(context);
    final plates = [
      for (final l in order.lines)
        if (l.dish.image != null) l.dish.image,
    ];
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlateStage(
                  color: r.color,
                  plates: plates.isEmpty ? r.heroPlates : plates,
                  // Both questions are in sight, on a small phone too.
                  height: media.size.height * 0.31 / media.textScaler.scale(1),
                  layout: PlateLayout.scattered,
                  radius: BorderRadius.zero,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FitWords(
                        child: Text(
                          context.tr('Enjoy your meal!', 'En Guete!'),
                          style: GText.display,
                        ),
                      ),
                      const SizedBox(height: GSpace.s),
                      Text(
                        order.pickup
                            ? context.tr(
                                'Thank you for ordering at ${r.name}.',
                                'Danke für deine Bestellung bei ${r.name}.',
                              )
                            : context.tr(
                                'Your food from ${r.name} is with you. Thank you for your order.',
                                'Dein Essen von ${r.name} ist bei dir. Danke für deine Bestellung.',
                              ),
                        style: GText.body.secondary(context),
                      ),
                      if (order.alcoholKept) ...[
                        const SizedBox(height: GSpace.l),
                        KeptNote(order),
                      ],
                      const SizedBox(height: GSpace.xl),
                      RateOrder(
                        restaurant: r.name,
                        delivered: !order.pickup,
                        food: order.foodStars,
                        delivery: order.deliveryStars,
                        onFood: (v) => store.rate(order, food: v),
                        onDelivery: (v) => store.rate(order, delivery: v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              children: [
                GButton(
                  context.tr('Done', 'Fertig'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                GTextAction(
                  context.tr('Show the receipt', 'Beleg zeigen'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => OrderPage(orderId: order.id),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
