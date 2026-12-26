import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/restaurant_card.dart';

/// The one loud thing on Discover: the first partner on a full colour stage.
class PartnerStage extends StatelessWidget {
  const PartnerStage({
    super.key,
    required this.restaurant,
    required this.onTap,
  });

  final Restaurant restaurant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final open = GryffScope.of(context).isOpen(r.id);
    return Stack(
      children: [
        GTap(
          onTap: onTap,
          focusRadius: const BorderRadius.all(Radius.circular(GRadius.sheet)),
          builder: (context, pressed) => ClipRRect(
            borderRadius: const BorderRadius.all(
              Radius.circular(GRadius.sheet),
            ),
            child: ColoredBox(
              color: pressedShade(r.color, pressed),
              child: LayoutBuilder(
                builder: (context, box) =>
                    _content(context, box.maxWidth, open),
              ),
            ),
          ),
        ),
        Positioned(right: 12, top: 12, child: HeartButton(r)),
      ],
    );
  }

  Widget _content(BuildContext context, double w, bool open) {
    final r = restaurant;
    final plates = r.heroPlates;
    Widget plate(int i, double size) => Opacity(
      opacity: open ? 1 : 0.4,
      child: PlateImage(i < plates.length ? plates[i] : null, size: size),
    );
    return Stack(
      children: [
        Positioned(right: -w * 0.2, top: -w * 0.1, child: plate(0, w * 0.86)),
        Positioned(left: -w * 0.16, top: w * 0.32, child: plate(1, w * 0.46)),
        Padding(
          padding: EdgeInsets.fromLTRB(20, w * 0.82, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  r.name,
                  maxLines: 1,
                  style: GText.display.onPlate.copyWith(fontSize: 44),
                ),
              ),
              const SizedBox(height: 4),
              Text(r.blurb.of(context), style: GText.body.onPlate),
              const SizedBox(height: GSpace.m),
              RestaurantFacts(r, color: GColors.ink),
            ],
          ),
        ),
        Positioned(
          left: 16,
          top: 16,
          child: StatusTag(
            open
                ? context.tr(
                    'First partner in Basel',
                    'Erster Partner in Basel',
                  )
                : context.tr('Closed right now', 'Gerade geschlossen'),
            tone: GTone.strong,
          ),
        ),
      ],
    );
  }
}
