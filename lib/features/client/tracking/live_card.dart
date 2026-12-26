import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import 'order_story.dart';
import 'plate_ring.dart';

/// A running order in one line, over every tab.
class LiveCard extends StatelessWidget {
  const LiveCard(this.order, {super.key, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final story = OrderStory.of(context, store, order);
    return GTap(
      onTap: onTap,
      shrink: true,
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
        decoration: BoxDecoration(
          color: pressedShade(GColors.ink, pressed),
          borderRadius: GRadius.cardAll,
          boxShadow: GShadow.float,
        ),
        child: Beat(
          builder: (context, now) => Row(
            children: [
              PlateRing(
                image:
                    order.lines
                        .map((l) => l.dish.image)
                        .firstWhere((i) => i != null, orElse: () => null) ??
                    r.heroPlates.firstOrNull,
                size: 52,
                share: order.cookedAt(now),
                color: r.color,
              ),
              const SizedBox(width: GSpace.m),
              Expanded(
                child: Text(
                  order.active
                      ? story.title
                      : context.tr(
                          'Enjoy your meal! How was it?',
                          'En Guete! Wie war es?',
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GText.bodyStrong.onInk.copyWith(height: 1.2),
                ),
              ),
              const SizedBox(width: GSpace.s),
              if (hasMinutes(order))
                Text(
                  minutesLabel(context, store.etaOf(order)),
                  style: GText.title.onInk.copyWith(fontSize: 20),
                )
              else
                const Icon(Icons.chevron_right_rounded, color: GColors.paper),
            ],
          ),
        ),
      ),
    );
  }
}
