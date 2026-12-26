import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import 'order_story.dart';
import 'plate_ring.dart';

/// The head of the tracking panel: how long it still takes and what happens
/// now, on the restaurant's colour. The plate at the right fills its rim
/// while it cooks, then the vehicle takes its place.
class LiveStage extends StatelessWidget {
  const LiveStage(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final story = OrderStory.of(context, store, order);
    return Container(
      width: double.infinity,
      color: r.color,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(right: -62, top: 14, child: _picture(store)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Leaves the plate alone at the right.
                Padding(
                  padding: const EdgeInsets.only(right: 128),
                  child: hasMinutes(order)
                      ? _Minutes(order)
                      : FitWords(
                          child: Text(
                            story.title,
                            style: GText.display.onPlate,
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 136),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hasMinutes(order))
                          Text(story.title, style: GText.subheading.onPlate),
                        if (story.detail.isNotEmpty)
                          Text(story.detail, style: GText.small.onPlate),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _picture(GryffStore store) {
    const size = 196.0;
    final riding =
        order.phase == OrderPhase.onTheWay || order.phase == OrderPhase.arrived;
    final vehicle = store.courierOf(order)?.vehicle;
    if (riding && vehicle != null) {
      return Image.asset(
        vehicle.asset,
        width: size,
        height: size,
        excludeFromSemantics: true,
        frameBuilder: (_, child, _, _) =>
            Transform.rotate(angle: -0.62, child: child),
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          padding: const EdgeInsets.only(left: 12, top: 12),
          alignment: Alignment.topLeft,
          child: Icon(vehicleIcon(vehicle.name), size: 96, color: GColors.ink),
        ),
      );
    }
    final image = order.lines
        .map((l) => l.dish.image)
        .firstWhere((i) => i != null, orElse: () => null);
    return Beat(
      builder: (context, now) => PlateRing(
        image:
            image ??
            store.restaurant(order.restaurantId).heroPlates.firstOrNull,
        size: size,
        share: order.cookedAt(now),
      ),
    );
  }
}

class _Minutes extends StatelessWidget {
  const _Minutes(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    return Beat(
      builder: (context, _) {
        final minutes = wholeMinutes(store.etaOf(order));
        return Semantics(
          label: context.tr(
            'About $minutes ${minutes == 1 ? 'minute' : 'minutes'} left',
            'Noch etwa $minutes ${minutes == 1 ? 'Minute' : 'Minuten'}',
          ),
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$minutes',
                  textScaler: TextScaler.noScaling,
                  style: GText.bigNumber.onPlate.copyWith(
                    fontSize: 92,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -5,
                    height: 0.86,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  context.tr('min', 'Min.'),
                  textScaler: TextScaler.noScaling,
                  style: GText.title.onPlate,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
