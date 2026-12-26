import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import '../common/nav.dart';
import '../tracking/live_card.dart';
import '../tracking/order_story.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({
    super.key,
    required this.onOpen,
    required this.onDiscover,
    required this.bottomInset,
  });

  final ValueChanged<Order> onOpen;
  final VoidCallback onDiscover;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final orders = GryffScope.of(context).myOrders;
    final live = orders.where((o) => o.active).toList();
    final past = orders.where((o) => !o.active).toList();
    return SafeArea(
      bottom: false,
      child: orders.isEmpty
          ? EmptyState(
              icon: Icons.receipt_long_rounded,
              message: context.tr(
                'Your first order will show up here.',
                'Hier erscheint deine erste Bestellung.',
              ),
              actionLabel: context.tr('Find a restaurant', 'Restaurant finden'),
              onAction: onDiscover,
            )
          : ListView(
              padding: EdgeInsets.only(bottom: 24 + bottomInset),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: FitWords(
                    child: Text(
                      context.tr('Orders', 'Bestellungen'),
                      style: GText.display,
                    ),
                  ),
                ),
                for (final o in live)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: LiveCard(o, onTap: () => onOpen(o)),
                  ),
                if (past.isNotEmpty) ...[
                  if (live.isNotEmpty)
                    SectionHeader(context.tr('Earlier', 'Früher')),
                  for (final o in past) _Past(o, onOpen: () => onOpen(o)),
                ],
              ],
            ),
    );
  }
}

class _Past extends StatelessWidget {
  const _Past(this.order, {required this.onOpen});

  final Order order;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final done = order.end == OrderEnd.open;
    final plate = order.lines
        .map((l) => l.dish.image)
        .firstWhere((i) => i != null, orElse: () => null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GTap(
            onTap: onOpen,
            label: context.tr('Open the order', 'Bestellung öffnen'),
            focusRadius: GRadius.controlAll,
            builder: (context, pressed) => ClipRRect(
              borderRadius: GRadius.cardAll,
              child: Container(
                width: 96,
                height: 112,
                color: pressedShade(r.color, pressed),
                child: Stack(
                  children: [
                    Positioned(
                      left: 16,
                      top: 20,
                      child: PlateImage(
                        plate ?? r.heroPlates.firstOrNull,
                        size: 116,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GTap(
                  onTap: onOpen,
                  builder: (context, pressed) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(r.name, style: GText.subheading),
                          ),
                          if (done) Text(chf(order.total), style: GText.number),
                        ],
                      ),
                      Text(
                        done
                            ? dayLabel(context, order.placedAt, store.now())
                            : '${OrderStory.of(context, store, order).title} '
                                  '${dayLabel(context, order.placedAt, store.now(), inside: true)}',
                        style: GText.small.secondary(context),
                      ),
                      Text(
                        linesLabel(context, order.lines),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GText.small.secondary(context),
                      ),
                    ],
                  ),
                ),
                GTextAction(
                  context.tr('Order again', 'Nochmals bestellen'),
                  alignment: Alignment.centerLeft,
                  onTap: () => orderAgain(context, order),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
