import 'dart:math' as math;

import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../common/restaurant_card.dart';

/// The restaurant's colour and plates. Shrinks to a white bar with the name.
class RestaurantHeader extends SliverPersistentHeaderDelegate {
  RestaurantHeader({
    required this.restaurant,
    required this.safeTop,
    required this.scaler,
    required this.onInfo,
  });

  final Restaurant restaurant;
  final double safeTop;
  final TextScaler scaler;
  final VoidCallback onInfo;

  static const _stage = 264.0;
  static const _bar = 64.0;

  double get _words =>
      scaler.scale(34) * 1.04 + scaler.scale(14) * 1.4 + 4 + 24;

  @override
  double get minExtent => safeTop + _bar;

  @override
  double get maxExtent => safeTop + _stage + _words;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final way = maxExtent - minExtent;
    final closed = ((shrink - way + 70) / 50).clamp(0.0, 1.0);
    final solid = closed > 0.5;
    final kind = solid ? GIconButtonKind.plain : GIconButtonKind.floating;
    return ClipRect(
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: -math.min(shrink, way),
            height: maxExtent,
            child: _colour(context),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: minExtent,
            child: ColoredBox(
              color: GColors.paper.withValues(alpha: closed),
              child: Padding(
                padding: EdgeInsets.only(top: safeTop, left: 12, right: 12),
                child: Row(
                  children: [
                    GIconButton(
                      Icons.arrow_back_rounded,
                      kind: kind,
                      label: context.tr('Back', 'Zurück'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Opacity(
                        opacity: closed,
                        child: ExcludeSemantics(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              restaurant.name,
                              maxLines: 1,
                              style: GText.title.copyWith(fontSize: 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GIconButton(
                      Icons.info_outline_rounded,
                      kind: kind,
                      label: context.tr(
                        'About ${restaurant.name}',
                        'Über ${restaurant.name}',
                      ),
                      onPressed: onInfo,
                    ),
                    SizedBox(width: solid ? 0 : 8),
                    HeartButton(restaurant, kind: kind),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _colour(BuildContext context) {
    final r = restaurant;
    return ColoredBox(
      color: r.color,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // Only the edges of the screen cut the plates.
          Positioned(
            right: -78,
            top: safeTop - 52,
            child: PlateImage(r.heroPlates.elementAtOrNull(0), size: 312),
          ),
          Positioned(
            left: -52,
            top: safeTop + 76,
            child: PlateImage(r.heroPlates.elementAtOrNull(1), size: 164),
          ),
          Positioned(left: 0, right: 0, bottom: 20, child: _name(context)),
        ],
      ),
    );
  }

  Widget _name(BuildContext context) {
    final r = restaurant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: GSpace.page,
          child: Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(r.name, maxLines: 1, style: GText.display.onPlate),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: GSpace.page,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  r.cuisine.of(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GText.small.onPlate,
                ),
              ),
              const SizedBox(width: 14),
              const Icon(Icons.star_rounded, size: 18, color: GColors.ink),
              const SizedBox(width: 3),
              Text(
                '${r.rating.toStringAsFixed(1)} (${r.ratingCount})',
                maxLines: 1,
                semanticsLabel: context.tr(
                  'Rated ${r.rating} out of 5 by ${r.ratingCount} customers',
                  'Bewertung ${r.rating} von 5 aus ${r.ratingCount} Stimmen',
                ),
                style: GText.smallStrong.onPlate,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(RestaurantHeader old) =>
      old.restaurant != restaurant ||
      old.safeTop != safeTop ||
      old.scaler != scaler;
}
