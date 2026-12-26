import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../words.dart';
import 'courier_line.dart';
import 'order_actions.dart';
import 'order_items.dart';
import 'order_page.dart';

/// An order that is being cooked, waits for pickup or is on the way.
class OrderCard extends StatelessWidget {
  const OrderCard(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final color = store.restaurant(order.restaurantId).color;
    final stage = Stage.of(order);
    return GCard(
      onTap: () => openOrder(context, order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.number, style: GText.title),
                    const SizedBox(height: 2),
                    Text(shortName(order.customer), style: GText.bodyStrong),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (stage == Stage.kitchen)
                _CookingTime(order)
              else if (stage == Stage.ready)
                StatusTag(context.tr('Ready', 'Fertig'), tone: GTone.good, icon: Icons.check_rounded),
            ],
          ),
          Text(
            order.pickup
                ? context.tr('Picks it up here', 'Holt selbst ab')
                : '${streetOf(order.place)}, ${distanceOf(order)}',
            style: GText.small.secondary(context),
          ),
          if (stage == Stage.kitchen) ...[const SizedBox(height: 12), CookingBar(order, color: color)],
          if (stage != Stage.onTheWay) ...[
            const SizedBox(height: 14),
            OrderItems(order, limit: 4),
            KitchenNote(order),
          ],
          if (!order.pickup && (!order.needsCourier || lastRefusal(order) != null)) ...[
            const SizedBox(height: 14),
            CourierLine(order),
          ],
          OrderActions(order, top: 14),
        ],
      ),
    );
  }
}

/// Minutes until the food should be ready, brick red when it is late.
class _CookingTime extends StatelessWidget {
  const _CookingTime(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) => Beat(
    builder: (context, now) {
      final late = lateBy(GryffScope.read(context), order, now);
      final isLate = late > Duration.zero;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            tight(minutesLabel(context, isLate ? late : order.cookLeftAt(now))),
            style: GText.title.copyWith(
              color: isLate ? GColors.brick : GColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            isLate ? context.tr('late', 'zu spät') : context.tr('left', 'übrig'),
            style: GText.smallStrong.tint(isLate ? GColors.brick : GColors.slate),
          ),
        ],
      );
    },
  );
}

/// How much of the cooking time has passed.
class CookingBar extends StatelessWidget {
  const CookingBar(this.order, {super.key, required this.color});

  final Order order;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Beat(
      builder: (context, now) {
        final done = order.cookedAt(now);
        return ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: ColoredBox(
            color: GColors.mist,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: done.clamp(0.02, 1),
                child: SizedBox(height: 8, child: ColoredBox(color: done >= 1 ? GColors.brick : color)),
              ),
            ),
          ),
        );
      },
    ),
  );
}
