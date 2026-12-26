import '../../../core/format.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../words.dart';

/// Somebody who can be asked, with the time to the restaurant and the price,
/// or the reason why not.
class DispatchRow extends StatelessWidget {
  const DispatchRow({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
    this.quickest = false,
    this.cheapest = false,
    this.favourite = false,
  });

  final DispatchOption option;
  final bool selected;
  final VoidCallback? onTap;
  final bool quickest;
  final bool cheapest;
  final bool favourite;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final off = option.hurdle != null;
    final courier = option.courier;
    final partner = option.partner;
    final vehicle = courier?.vehicle.label(context);
    final ink = off ? p.secondary : p.text;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: GTap(
        onTap: onTap,
        selected: selected,
        inGroup: true,
        focusRadius: GRadius.controlAll,
        builder: (context, pressed) => Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : pressedShade(off ? p.surface : p.fill, pressed),
            borderRadius: GRadius.controlAll,
            border: Border.all(
              color: selected
                  ? p.accent
                  : off
                  ? p.line
                  : p.fill,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Opacity(
                opacity: off ? 0.45 : 1,
                child: PersonBadge(
                  option.name,
                  color: courier?.color ?? partner!.color,
                  vehicle: courier?.vehicle.name,
                  size: 46,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(option.name, style: GText.subheading.tint(ink)),
                              if (favourite)
                                Icon(
                                  Icons.star_rounded,
                                  size: 20,
                                  color: GColors.gold,
                                  semanticLabel: context.tr('Favourite', 'Favorit'),
                                ),
                              if (quickest)
                                StatusTag(context.tr('Quickest', 'Am schnellsten'), tone: GTone.strong),
                              if (cheapest)
                                StatusTag(context.tr('Cheapest', 'Am günstigsten'), tone: GTone.good),
                            ],
                          ),
                        ),
                        if (partner != null) ...[
                          const SizedBox(width: 10),
                          Text(
                            chf(option.price),
                            style: GText.number.copyWith(
                              fontWeight: FontWeight.w700,
                              color: ink,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (partner != null)
                      Text(partner.about.of(context), style: GText.small.secondary(context))
                    else if (!off)
                      Text(
                        context.tr('$vehicle, on duty', '$vehicle, im Dienst'),
                        style: GText.small.secondary(context),
                      ),
                    Text(
                      off ? _why(context, vehicle) : _when(context),
                      style: off ? GText.small.secondary(context) : GText.smallStrong,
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

  String _when(BuildContext context) {
    final time = tight(minutesLabel(context, option.eta));
    return option.courier == null
        ? context.tr('At the restaurant in about $time', 'In etwa $time beim Restaurant')
        : context.tr('Here in about $time', 'In etwa $time hier');
  }

  /// The [vehicle] is given for the own team only.
  String _why(BuildContext context, String? vehicle) => vehicle == null
      ? switch (option.hurdle!) {
          Hurdle.offDuty => context.tr('Nobody on duty right now', 'Gerade niemand im Dienst'),
          Hurdle.busy => context.tr('Everybody is busy right now', 'Gerade sind alle unterwegs'),
          Hurdle.declined => context.tr('Has declined this order', 'Hat diese Bestellung abgelehnt'),
          Hurdle.carFreeZone => context.tr('May not drive there now', 'Darf dort jetzt nicht fahren'),
        }
      : switch (option.hurdle!) {
          Hurdle.offDuty => context.tr('$vehicle, off duty', '$vehicle, nicht im Dienst'),
          Hurdle.busy => context.tr(
            '$vehicle, busy with another delivery',
            '$vehicle, gerade mit einer anderen Lieferung unterwegs',
          ),
          Hurdle.declined => context.tr(
            '$vehicle, has declined this order',
            '$vehicle, hat diese Bestellung abgelehnt',
          ),
          Hurdle.carFreeZone => context.tr(
            '$vehicle, may not drive there now',
            '$vehicle, darf dort jetzt nicht fahren',
          ),
        };
}
