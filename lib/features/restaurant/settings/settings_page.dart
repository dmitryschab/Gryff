import '../../../core/format.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../shell/demo_settings.dart';
import '../widgets/page_frame.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(store.operatorRestaurantId);
    return PageFrame(
      title: context.tr('Settings', 'Einstellungen'),
      children: [
        SectionHeader(r.name),
        RowCard(
          indent: 58,
          children: [
            GRow(
              icon: Icons.place_outlined,
              title: r.address,
              subtitle: context.tr('Couriers pick up here', 'Hier holen Kuriere ab'),
            ),
            GRow(
              icon: Icons.schedule_rounded,
              title: context.tr('Opening hours', 'Öffnungszeiten'),
              subtitle: r.hours ?? context.tr('Not entered yet', 'Noch nicht eingetragen'),
            ),
            GRow(
              icon: Icons.shopping_bag_outlined,
              title: context.tr('Minimum order', 'Mindestbestellwert'),
              value: r.minOrder == 0 ? context.tr('None', 'Keiner') : chf(r.minOrder),
            ),
            GRow(
              icon: Icons.badge_outlined,
              title: context.tr('Legal name and VAT number', 'Rechtlicher Name und MWST-Nummer'),
              subtitle: context.tr(
                'They go on every receipt, because you are the seller. We enter them together before you go live.',
                'Sie stehen auf jedem Beleg, denn du bist der Verkäufer. Wir tragen sie zusammen ein, bevor du startest.',
              ),
              trailing: StatusTag(context.tr('Missing', 'Fehlt'), tone: GTone.waiting),
            ),
          ],
        ),
        SectionHeader(context.tr('Language', 'Sprache')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GCard(
            padding: const EdgeInsets.all(12),
            child: GSegmented<Lang>(
              value: store.lang,
              onChanged: (value) => store.update(() => store.lang = value),
              segments: const [GSegment(Lang.en, 'English'), GSegment(Lang.de, 'Deutsch')],
            ),
          ),
        ),
        SectionHeader(context.tr('Demo', 'Demo')),
        RowCard(
          indent: 58,
          children: [
            GRow(
              icon: Icons.tune_rounded,
              title: context.tr('Demo settings', 'Demo-Einstellungen'),
              subtitle: context.tr('Speed, other roles, start over', 'Tempo, andere Rollen, neu beginnen'),
              onTap: () => openDemoSettings(context),
            ),
          ],
        ),
      ],
    );
  }
}
