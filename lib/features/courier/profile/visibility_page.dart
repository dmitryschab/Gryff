import '../../../core/format.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/courier_page.dart';

/// Who sees what, and for how long.
class VisibilityPage extends StatelessWidget {
  const VisibilityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final me = store.me;
    final employer = store.employerOf(me);
    return CourierPage(
      title: context.tr('What others can see about me', 'Was andere über mich sehen'),
      children: [
        _Who(
          icon: Icons.nightlight_outlined,
          title: context.tr('Off duty', 'Nicht im Dienst'),
          text: context.tr('Nobody sees where you are.', 'Niemand sieht, wo du bist.'),
        ),
        _Who(
          icon: Icons.schedule_rounded,
          title: context.tr('Waiting for a delivery', 'Beim Warten'),
          text: me.isPartner
              ? context.tr(
                  'Only $employer sees your position. Restaurants see neither you nor your name.',
                  'Nur $employer sieht deine Position. Restaurants sehen weder dich noch deinen Namen.',
                )
              : context.tr(
                  '$employer sees that you are on duty, but not where.',
                  '$employer sieht, dass du im Dienst bist, aber nicht wo.',
                ),
        ),
        _Who(
          icon: Icons.storefront_outlined,
          title: context.tr('After you accept', 'Sobald du annimmst'),
          text: context.tr(
            'The restaurant sees your first name, your vehicle, who you work for and your position.',
            'Das Restaurant sieht deinen Vornamen, dein Fahrzeug, deinen Arbeitgeber und deine Position.',
          ),
        ),
        _Who(
          icon: Icons.home_outlined,
          title: context.tr('After you pick up the food', 'Sobald du das Essen hast'),
          text: context.tr(
            'The customer sees the same, for this one delivery.',
            'Die Kundschaft sieht dasselbe, nur für diese eine Lieferung.',
          ),
        ),
        _Who(
          icon: Icons.location_off_outlined,
          title: context.tr('After the drop-off', 'Nach der Übergabe'),
          text: context.tr(
            'It ends for the restaurant and the customer. You no longer see their name and address either.',
            'Für Restaurant und Kundschaft ist Schluss. Auch du siehst Name und Adresse nicht mehr.',
          ),
        ),
        _Who(
          icon: Icons.star_outline_rounded,
          title: context.tr('Never', 'Nie'),
          text: context.tr(
            'Your phone number, stars for you as a person, or how often you decline.',
            'Deine Telefonnummer, Sterne für dich als Person oder wie oft du ablehnst.',
          ),
        ),
      ],
    );
  }
}

class _Who extends StatelessWidget {
  const _Who({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
              child: Icon(icon, size: 24, color: p.text),
            ),
            const SizedBox(width: GSpace.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GText.subheading),
                  const SizedBox(height: 2),
                  Text(text, style: GText.body.copyWith(color: p.secondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
