import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import 'labels.dart';

/// Time, fee and minimum order, always as amounts and never hidden.
class RestaurantFacts extends StatelessWidget {
  const RestaurantFacts(this.restaurant, {super.key, this.color});

  final Restaurant restaurant;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final quote = GryffScope.of(context).quote(restaurant);
    return Wrap(
      spacing: 14,
      runSpacing: 2,
      children: [
        InfoBit(
          Icons.schedule_rounded,
          rangeLabel(context, quote),
          color: color,
        ),
        InfoBit(
          Icons.pedal_bike_rounded,
          deliveryLabel(context, quote.deliveryFee),
          color: color,
        ),
        InfoBit(
          Icons.shopping_bag_outlined,
          minimumLabel(context, restaurant),
          color: color,
        ),
      ],
    );
  }
}

class HeartButton extends StatelessWidget {
  const HeartButton(
    this.restaurant, {
    super.key,
    this.kind = GIconButtonKind.floating,
  });

  final Restaurant restaurant;
  final GIconButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final on = GryffScope.of(context).favourites.contains(restaurant.id);
    return GIconButton(
      on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      kind: kind,
      color: on ? GColors.brick : null,
      label: on
          ? context.tr(
              'Remove ${restaurant.name} from favourites',
              '${restaurant.name} aus den Favoriten entfernen',
            )
          : context.tr(
              'Add ${restaurant.name} to favourites',
              '${restaurant.name} zu den Favoriten',
            ),
      onPressed: () => GryffScope.read(context).toggleFavourite(restaurant.id),
    );
  }
}

/// A restaurant in a list: plates cut by the edges, then the facts.
class RestaurantCard extends StatelessWidget {
  const RestaurantCard({
    super.key,
    required this.restaurant,
    required this.onTap,
    this.width,
    this.layout = PlateLayout.row,
  });

  final Restaurant restaurant;
  final VoidCallback onTap;

  /// Set for a small card in a row that scrolls sideways.
  final double? width;
  final PlateLayout layout;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final open = GryffScope.of(context).isOpen(r.id);
    final small = width != null;
    return SizedBox(
      width: width,
      child: Stack(
        children: [
          GTap(
            onTap: onTap,
            focusRadius: GRadius.cardAll,
            builder: (context, pressed) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Opacity(
                  opacity: open ? 1 : 0.4,
                  child: PlateStage(
                    color: pressedShade(r.color, pressed),
                    plates: r.heroPlates,
                    height: small ? 136 : 176,
                    layout: layout,
                  ),
                ),
                const SizedBox(height: GSpace.m),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: FitWords(
                        child: Text(
                          r.name,
                          maxLines: small ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: small
                              ? GText.title.copyWith(fontSize: 18)
                              : GText.title,
                        ),
                      ),
                    ),
                    const SizedBox(width: GSpace.s),
                    Padding(
                      padding: EdgeInsets.only(top: small ? 0 : 4),
                      child: Rating(
                        r.rating,
                        count: small ? null : r.ratingCount,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  r.cuisine.of(context),
                  maxLines: small ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: GText.small.secondary(context),
                ),
                const SizedBox(height: 6),
                RestaurantFacts(r),
              ],
            ),
          ),
          if (!open)
            Positioned(
              left: GSpace.m,
              top: GSpace.m,
              child: StatusTag(
                context.tr('Closed right now', 'Gerade geschlossen'),
                tone: GTone.strong,
              ),
            ),
          Positioned(right: 8, top: 8, child: HeartButton(r)),
        ],
      ),
    );
  }
}
