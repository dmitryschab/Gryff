import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';

/// A dish in the menu: words at the left, the plate at the right.
class DishRow extends StatelessWidget {
  const DishRow({super.key, required this.dish, required this.onTap});

  final Dish dish;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final store = GryffScope.of(context);
    final soldOut = store.soldOut.contains(dish.id);
    final inBasket = store.basket
        .where((l) => l.dish.id == dish.id)
        .fold(0, (sum, l) => sum + l.quantity);
    final tags = shownTags(dish);
    final ink = soldOut ? p.secondary : p.text;
    return GTap(
      onTap: onTap,
      builder: (context, pressed) => Container(
        color: pressed ? p.text.withValues(alpha: 0.05) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dish.name.of(context),
                    style: GText.subheading.tint(ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dish.desc.of(context),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GText.small.secondary(context),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        chf(store.priceOf(dish)),
                        style: GText.number.tint(ink),
                      ),
                      if (soldOut)
                        StatusTag(
                          context.tr('Sold out today', 'Heute ausverkauft'),
                          tone: GTone.bad,
                        ),
                      for (final tag in tags)
                        InfoBit(
                          tagIcon(tag),
                          tagLabel(context, tag),
                          color: tag == 'spicy' ? p.bad : p.good,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (dish.image != null || inBasket > 0) ...[
              const SizedBox(width: 14),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  if (dish.image != null)
                    Opacity(
                      opacity: soldOut ? 0.4 : 1,
                      child: PlateImage(dish.image, size: 104),
                    )
                  else
                    const SizedBox(width: 30, height: 30),
                  if (inBasket > 0)
                    Positioned(right: 0, top: 0, child: _Count(inBasket)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: GColors.cobalt,
      shape: BoxShape.circle,
      border: Border.all(color: GColors.paper, width: 2),
    ),
    child: Text(
      '$count',
      textScaler: TextScaler.noScaling,
      semanticsLabel: context.tr('$count in the basket', '$count im Warenkorb'),
      style: GText.label.onInk.copyWith(fontWeight: FontWeight.w800),
    ),
  );
}
