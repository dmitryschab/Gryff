import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../widgets/outside_sheet.dart';

/// A partner company: prices, vehicles, how it works. No names of drivers.
Future<void> showPartner(BuildContext context, Partner partner) => showGSheet<void>(
  context,
  title: partner.name,
  padding: const EdgeInsets.only(bottom: 8),
  builder: (context) {
    final store = GryffScope.of(context);
    final vehicles = {for (final d in store.driversOf(partner.id)) d.vehicle}.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    const pad = EdgeInsets.symmetric(horizontal: 20);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: pad,
          child: Text(partner.about.of(context), style: GText.body),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: pad,
          child: Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final v in vehicles) InfoBit(vehicleIcon(v.name), v.label(context), color: GColors.ink),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Padding(padding: pad, child: _Prices(partner.color)),
        SectionHeader(context.tr('How it works', 'So funktioniert es')),
        for (final (icon, text) in [
          (
            Icons.touch_app_outlined,
            context.tr(
              'You book the company for one delivery, at a price that is fixed in advance.',
              'Du buchst die Firma für eine Lieferung, zu einem Preis, der vorher feststeht.',
            ),
          ),
          (
            Icons.alt_route_rounded,
            context.tr(
              'The company says yes or no and decides who drives.',
              'Die Firma sagt Ja oder Nein und entscheidet, wer fährt.',
            ),
          ),
          (
            Icons.verified_user_outlined,
            context.tr(
              'It employs, pays and insures its people.',
              'Sie stellt ihre Leute an, bezahlt und versichert sie.',
            ),
          ),
        ])
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 24),
                const SizedBox(width: 14),
                Expanded(child: Text(text, style: GText.body)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        GSwitchRow(
          icon: Icons.star_outline_rounded,
          title: context.tr('Favourite', 'Favorit'),
          subtitle: context.tr('Gets a star in the list', 'Bekommt einen Stern in der Liste'),
          value: store.favouritePartners.contains(partner.id),
          onChanged: (_) => store.toggleFavouritePartner(partner.id),
        ),
      ],
    );
  },
  footer: (context) => GButton(
    context.tr('Call the dispatch desk', 'Disposition anrufen'),
    kind: GButtonKind.soft,
    icon: Icons.call_rounded,
    onPressed: () => showCall(context, name: partner.name, phone: partner.phone),
  ),
);

class _Prices extends StatelessWidget {
  const _Prices(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
    decoration: BoxDecoration(color: color, borderRadius: GRadius.cardAll),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr('Price per delivery', 'Preis pro Lieferung'), style: GText.smallStrong.onPlate),
        const SizedBox(height: 6),
        for (final (i, zone) in Pricing.partnerZones.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    i < Pricing.partnerZones.length - 1
                        ? context.tr('Up to ${zone.km} km', 'Bis ${zone.km} km')
                        : context.tr('Longer trips', 'Längere Wege'),
                    style: GText.body.onPlate,
                  ),
                ),
                Text(chf(zone.price), style: GText.subheading.onPlate),
              ],
            ),
          ),
      ],
    ),
  );
}
