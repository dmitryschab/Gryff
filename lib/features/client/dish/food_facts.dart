import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import '../common/sheets.dart';

/// Allergens and the origin of meat and fish, or a clear word that they are
/// not confirmed. Always visible before the dish goes into the basket.
class FoodFacts extends StatelessWidget {
  const FoodFacts(this.dish, {super.key});

  final Dish dish;

  bool get _meatless =>
      dish.tags.contains('vegetarian') || dish.tags.contains('vegan');

  @override
  Widget build(BuildContext context) {
    final r = GryffScope.of(context).restaurant(dish.restaurantId);
    final drink = isDrink(r, dish);
    final allergens = dish.allergens;
    final origin = dish.origin;
    final openQuestion =
        allergens == null || (origin == null && !_meatless && !drink);
    return GCard(
      color: context.palette.fill,
      // The action at the end brings its own room.
      padding: EdgeInsets.fromLTRB(16, 16, 16, openQuestion ? 4 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _part(
            context,
            context.tr('Allergens', 'Allergene'),
            allergens == null
                ? context.tr(
                    '${r.name} has not confirmed them yet.',
                    'Von ${r.name} noch nicht bestätigt.',
                  )
                : allergens.isEmpty
                ? context.tr(
                    'None of the 14 that must be declared',
                    'Keines der 14 deklarationspflichtigen',
                  )
                : allergens.map((a) => allergenLabel(context, a)).join(', '),
            warn: allergens == null,
          ),
          if (!drink) ...[
            const SizedBox(height: GSpace.m),
            _part(
              context,
              context.tr(
                'Origin of meat and fish',
                'Herkunft von Fleisch und Fisch',
              ),
              origin?.of(context) ??
                  (_meatless
                      ? context.tr(
                          'No meat, no fish',
                          'Kein Fleisch, kein Fisch',
                        )
                      : context.tr(
                          '${r.name} has not confirmed it yet.',
                          'Von ${r.name} noch nicht bestätigt.',
                        )),
              warn: origin == null && !_meatless,
            ),
          ],
          if (openQuestion)
            GTextAction(
              context.tr(
                'Ask ${r.name}, it is free',
                '${r.name} fragen, kostet nichts',
              ),
              alignment: Alignment.centerLeft,
              onTap: () => askRestaurant(context, r, dish: dish),
            ),
        ],
      ),
    );
  }

  Widget _part(
    BuildContext context,
    String title,
    String text, {
    required bool warn,
  }) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: GText.smallStrong),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (warn)
              const Padding(
                padding: EdgeInsets.only(right: 6, top: 1),
                child: Icon(
                  Icons.help_outline_rounded,
                  size: 18,
                  color: GColors.slate,
                ),
              ),
            Expanded(child: Text(text, style: GText.small)),
          ],
        ),
      ],
    ),
  );
}

/// Stands next to every beer and wine.
class AgeNote extends StatelessWidget {
  const AgeNote(this.age, {super.key, this.pickup = false});

  final int age;
  final bool pickup;

  @override
  Widget build(BuildContext context) => GCard(
    color: context.palette.waitSoft,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.badge_outlined),
        const SizedBox(width: GSpace.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Alcohol, from $age', 'Alkohol, ab $age'),
                style: GText.bodyStrong,
              ),
              Text(
                pickup
                    ? context.tr(
                        'Your ID is checked at the counter. Without a valid ID the restaurant keeps the alcohol and you get that money back.',
                        'Am Tresen wird dein Ausweis geprüft. Ohne gültigen Ausweis behält das Restaurant den Alkohol und du bekommst das Geld dafür zurück.',
                      )
                    : context.tr(
                        'Your ID is checked at the door. Without a valid ID the alcohol goes back and you get that money back.',
                        'An der Tür wird dein Ausweis geprüft. Ohne gültigen Ausweis geht der Alkohol zurück und du bekommst das Geld dafür.',
                      ),
                style: GText.small,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
