import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../address/pins.dart';
import '../common/labels.dart';
import '../common/sheets.dart';

/// Address, hours, allergens and origin: everything about the seller.
Future<void> showRestaurantInfo(
  BuildContext context,
  Restaurant r,
) => showGSheet<void>(
  context,
  title: r.name,
  builder: (context) {
    final store = GryffScope.of(context);
    final unknown = r.dishes.any((d) => d.alcohol == 0 && d.allergens == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(r.blurb.of(context), style: GText.body),
        const SizedBox(height: GSpace.l),
        ClipRRect(
          borderRadius: GRadius.cardAll,
          child: SizedBox(
            height: 168,
            child: GryffMap(
              center: r.position,
              zoom: 15.4,
              interactive: false,
              layers: [
                PinLayer(pins: [restaurantPin(r)]),
              ],
            ),
          ),
        ),
        const SizedBox(height: GSpace.s),
        _fact(
          context,
          Icons.place_outlined,
          r.address,
          context.tr(
            '${metersLabel(store.quote(r).meters)} from your address',
            '${metersLabel(store.quote(r).meters)} von deiner Adresse',
          ),
        ),
        _fact(
          context,
          Icons.schedule_rounded,
          hoursOf(r) ??
              context.tr(
                'Opening hours not stated yet',
                'Öffnungszeiten noch nicht angegeben',
              ),
          store.isOpen(r.id)
              ? context.tr('Taking orders now', 'Nimmt gerade Bestellungen an')
              : context.tr('Closed right now', 'Gerade geschlossen'),
        ),
        _fact(
          context,
          Icons.shopping_bag_outlined,
          r.minOrder == 0
              ? context.tr('No minimum order', 'Kein Mindestbestellwert')
              : context.tr(
                  'Minimum order ${chf(r.minOrder)}',
                  'Mindestbestellwert ${chf(r.minOrder)}',
                ),
          r.minOrder == 0 ? null : smallOrderText(context, r),
        ),
        _fact(
          context,
          Icons.fact_check_outlined,
          context.tr('Allergens and origin', 'Allergene und Herkunft'),
          unknown
              ? context.tr(
                  '${r.name} has not confirmed them for every dish yet. Ask before you order if it matters to you.',
                  '${r.name} hat sie noch nicht für jedes Gericht bestätigt. Frag vor der Bestellung nach, wenn es für dich wichtig ist.',
                )
              : context.tr(
                  'You find them on every dish, before you add it.',
                  'Du findest sie bei jedem Gericht, bevor du es wählst.',
                ),
        ),
        _fact(
          context,
          Icons.storefront_outlined,
          context.tr('Sold by ${r.name}', 'Verkauft von ${r.name}'),
          r.real
              ? null
              : context.tr(
                  'This restaurant is a made-up example for the demo.',
                  'Dieses Restaurant ist ein erfundenes Beispiel für die Demo.',
                ),
        ),
      ],
    );
  },
  footer: (context) => GButton(
    context.tr('Ask the restaurant', 'Restaurant fragen'),
    kind: GButtonKind.dark,
    onPressed: () => askRestaurant(context, r),
  ),
);

/// The one fee that depends on the basket, explained before it can appear.
String smallOrderText(BuildContext context, Restaurant r) {
  final most = chf(Pricing.smallOrderFee(0.01, 1000));
  return context.tr(
    'Below ${chf(r.minOrder)} a small order fee of up to $most is added.',
    'Unter ${chf(r.minOrder)} kommt ein Zuschlag von höchstens $most dazu.',
  );
}

Widget _fact(
  BuildContext context,
  IconData icon,
  String title,
  String? subtitle,
) => GRow(
  icon: icon,
  title: title,
  subtitle: subtitle,
  padding: const EdgeInsets.symmetric(vertical: 10),
);
