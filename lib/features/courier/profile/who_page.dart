import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/seed.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/courier_page.dart';

/// Demo only: play another courier, or sit at the desk of a company.
class WhoPage extends StatelessWidget {
  const WhoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    void choose(VoidCallback change) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      change();
    }

    Widget person(Courier c) => _Choice(
      lead: PersonBadge(c.name, color: c.color),
      title: c.name,
      text: c.vehicle.label(context),
      selected: store.dispatcherFor == null && store.meId == c.id,
      onTap: () => choose(() => store.beCourier(c.id)),
    );
    // The restaurant that is on screen in the restaurant role, and always Kiatoria.
    final teams = {store.operatorRestaurantId, Seed.defaultRestaurant}.map(store.restaurant);
    return CourierPage(
      title: context.tr('Who do you want to be?', 'Wer möchtest du sein?'),
      children: [
        Padding(
          padding: GSpace.page,
          child: Text(
            context.tr(
              'Only in the demo. Everybody here is made up.',
              'Nur in der Demo. Alle Personen sind erfunden.',
            ),
            style: GText.body.copyWith(color: context.palette.secondary),
          ),
        ),
        SectionHeader(context.tr('At the desk', 'In der Disposition')),
        for (final company in store.partners)
          _Choice(
            lead: PersonBadge(company.name, color: company.color),
            title: context.tr('Desk of ${company.name}', 'Disposition von ${company.name}'),
            text: context.tr('Takes requests and picks who goes', 'Nimmt Anfragen an und wählt, wer fährt'),
            selected: store.dispatcherFor == company.id,
            onTap: () => choose(() => store.beDispatcher(company.id)),
          ),
        for (final restaurant in teams) ...[
          SectionHeader(context.tr('${restaurant.name}, own team', '${restaurant.name}, eigenes Team')),
          for (final c in store.team(restaurant.id)) person(c),
        ],
        for (final company in store.partners) ...[
          SectionHeader(company.name),
          for (final c in store.driversOf(company.id)) person(c),
        ],
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.lead,
    required this.title,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final Widget lead;
  final String title;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: GRow(
      lead: lead,
      title: title,
      subtitle: text,
      onTap: onTap,
      trailing: selected
          ? Icon(Icons.check_circle_rounded, color: context.palette.accent, size: 28)
          : const SizedBox.shrink(),
    ),
  );
}
