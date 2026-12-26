import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';

/// Texts that several customer screens share.
String rangeLabel(BuildContext context, Quote quote) {
  final (low, high) = quote.range;
  return context.tr('$low–$high min', '$low–$high Min.');
}

String minimumLabel(BuildContext context, Restaurant r) => r.minOrder == 0
    ? context.tr('No minimum order', 'Kein Mindestbestellwert')
    : context.tr('Minimum ${chf(r.minOrder)}', 'Mindestens ${chf(r.minOrder)}');

/// An amount that stays in one piece where a button or a sentence breaks.
String amount(num value) => chf(value).replaceAll(' ', '\u00A0');

/// "From 16", for beer and wine wherever they are listed.
String ageLabel(BuildContext context, int age) =>
    context.tr('From $age', 'Ab $age');

String deliveryLabel(BuildContext context, double fee) =>
    context.tr('Delivery ${chf(fee)}', 'Lieferung ${chf(fee)}');

const categories = <String, Txt>{
  'sushi': Txt('Sushi', 'Sushi'),
  'burger': Txt('Burgers', 'Burger'),
  'pizza': Txt('Pizza', 'Pizza'),
  'bowl': Txt('Bowls', 'Bowls'),
  'pasta': Txt('Pasta', 'Pasta'),
  'ramen': Txt('Ramen', 'Ramen'),
  'thai': Txt('Thai', 'Thai'),
  'curry': Txt('Curry', 'Curry'),
  'kebab': Txt('Kebab', 'Kebab'),
  'vegan': Txt('Vegan', 'Vegan'),
  'vietnamese': Txt('Vietnam', 'Vietnam'),
  'mezze': Txt('Mezze', 'Mezze'),
  'mexican': Txt('Mexico', 'Mexiko'),
  'swiss': Txt('Swiss', 'Schweiz'),
  'sweet': Txt('Sweet', 'Süsses'),
};

String tagLabel(BuildContext context, String tag) => switch (tag) {
  'vegetarian' => context.tr('Vegetarian', 'Vegetarisch'),
  'vegan' => context.tr('Vegan', 'Vegan'),
  'spicy' => context.tr('Spicy', 'Scharf'),
  'new' => context.tr('New', 'Neu'),
  _ => tag,
};

IconData tagIcon(String tag) => switch (tag) {
  'vegetarian' || 'vegan' => Icons.eco_rounded,
  'spicy' => Icons.local_fire_department_rounded,
  _ => Icons.auto_awesome_rounded,
};

/// Vegan dishes are vegetarian too, one of the two words is enough.
List<String> shownTags(Dish dish) => [
  for (final tag in dish.tags)
    if (tag != 'vegetarian' || !dish.tags.contains('vegan')) tag,
];

String allergenLabel(BuildContext context, String code) => switch (code) {
  'gluten' => context.tr('Gluten', 'Gluten'),
  'crustaceans' => context.tr('Crustaceans', 'Krebstiere'),
  'egg' => context.tr('Egg', 'Ei'),
  'fish' => context.tr('Fish', 'Fisch'),
  'peanuts' => context.tr('Peanuts', 'Erdnüsse'),
  'soy' => context.tr('Soy', 'Soja'),
  'milk' => context.tr('Milk', 'Milch'),
  'nuts' => context.tr('Nuts', 'Nüsse'),
  'celery' => context.tr('Celery', 'Sellerie'),
  'mustard' => context.tr('Mustard', 'Senf'),
  'sesame' => context.tr('Sesame', 'Sesam'),
  'sulphites' => context.tr('Sulphites', 'Sulfite'),
  'lupin' => context.tr('Lupin', 'Lupinen'),
  'molluscs' => context.tr('Molluscs', 'Weichtiere'),
  _ => code,
};

/// "Clarastrasse 12" out of "Clarastrasse 12, 4058 Basel".
String streetOf(Place place) => place.line.split(',').first;

/// Floor and bell. The saved places of the demo are written in English.
String hintOf(BuildContext context, Place place) => switch (place.hint) {
  '3rd floor, bell "Meier"' => context.tr(
    place.hint,
    '3. Stock, Klingel «Meier»',
  ),
  'Reception' => context.tr(place.hint, 'Empfang'),
  _ => place.hint,
};

String townOf(Place place) {
  final parts = place.line.split(',');
  return parts.length > 1 ? parts.last.trim() : '${place.postcode} Basel';
}

/// "Today, 19:40" or "21 December, 19:40". Only for times that are past.
/// With [inside] it goes on after other words: "Delivered today, 19:40".
String dayLabel(
  BuildContext context,
  DateTime t,
  DateTime now, {
  bool inside = false,
}) {
  final days = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  final day = switch (days) {
    0 when inside => context.tr('today', 'heute'),
    1 when inside => context.tr('yesterday', 'gestern'),
    0 => context.tr('Today', 'Heute'),
    1 => context.tr('Yesterday', 'Gestern'),
    _ => context.tr(
      '${t.day} ${_monthsEn[t.month - 1]}',
      '${t.day}. ${_monthsDe[t.month - 1]}',
    ),
  };
  return '$day, ${clock(t)}';
}

const _monthsEn = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _monthsDe = [
  'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', //
  'August', 'September', 'Oktober', 'November', 'Dezember',
];

/// "2 Miso Soup, 1 Bali Roll"
String linesLabel(BuildContext context, List<Line> lines) =>
    lines.map((l) => '${l.quantity} ${l.dish.name.of(context)}').join(', ');

/// "11:30–14:00, 17:30–22:00"
String? hoursOf(Restaurant r) => r.hours?.replaceAll('-', '–');

bool isDrink(Restaurant r, Dish dish) =>
    dish.alcohol > 0 || softDrinks(r).any((d) => d.id == dish.id);

/// Non-alcoholic drinks of a restaurant, for the basket.
Iterable<Dish> softDrinks(Restaurant r) => r.menu
    .where((s) => s.id == 'drinks')
    .expand((s) => s.dishes)
    .where((d) => d.alcohol == 0);
