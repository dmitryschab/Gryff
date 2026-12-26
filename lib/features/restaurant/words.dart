import '../../core/brand.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';

/// Where an order is, seen from the counter.
enum Stage {
  fresh,
  kitchen,
  ready,
  onTheWay,
  done;

  static Stage of(Order o) => !o.active
      ? done
      : switch (o.kitchen) {
          KitchenState.waiting => fresh,
          KitchenState.cooking => kitchen,
          KitchenState.ready => ready,
          KitchenState.handedOver => onTheWay,
        };

  String title(BuildContext context) => switch (this) {
    fresh => context.tr('New', 'Neu'),
    kitchen => context.tr('In the kitchen', 'In der Küche'),
    ready => context.tr('Ready', 'Fertig'),
    onTheWay => context.tr('On the way', 'Unterwegs'),
    done => context.tr('Done', 'Erledigt'),
  };

  /// For the narrow tiles on a phone.
  String short(BuildContext context) => this == kitchen ? context.tr('Kitchen', 'Küche') : title(context);
}

/// "Sam Meier" becomes "Sam M."
String shortName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.length < 2 || parts.last.endsWith('.')) return name;
  return '${parts.first} ${parts.last.characters.first}.';
}

/// Keeps a number and its unit on one line.
String tight(String text) => text.replaceAll(' ', '\u00A0');

String distanceOf(Order order) => tight(metersLabel(order.meters));

String streetOf(Place place) => place.line.split(',').first;

/// "4056 Basel", unless the line has it already.
String? townOf(Place place) =>
    place.postcode.isEmpty || place.line.contains(place.postcode) ? null : '${place.postcode} ${Brand.city}';

String orderTitle(BuildContext context, Order order) =>
    context.tr('Order ${order.number}', 'Bestellung ${order.number}');

/// Before the job is accepted only the company has a name here, never a driver.
String whoDelivers(BuildContext context, GryffStore store, Order order) {
  final company = store.partnerOf(order)?.name;
  final person = store.courierOf(order)?.name;
  if (company == null) return person ?? context.tr('Your team', 'Dein Team');
  if (person == null || order.courierState == CourierState.offered) return company;
  return context.tr('$person from $company', '$person von $company');
}

/// Name of whoever refused last, as long as nobody else was asked.
String? lastRefusal(Order order) {
  if (!order.needsCourier) return null;
  for (final e in order.events.reversed) {
    if (e.kind == OrderEventKind.offered) return null;
    if (e.kind == OrderEventKind.courierDeclined) return e.who;
  }
  return null;
}

/// How far the kitchen is behind, in the minutes people see.
Duration lateBy(GryffStore store, Order order, DateTime now) {
  final due = order.readyDue;
  if (order.kitchen != KitchenState.cooking || due == null || !now.isAfter(due)) return Duration.zero;
  return now.difference(due) * store.demoSpeed;
}

String payText(BuildContext context, Order order) {
  final cash = order.pay == PayWith.cash;
  if (order.end != OrderEnd.open) {
    return cash
        ? context.tr('Not paid', 'Nicht bezahlt')
        : context.tr('Goes back to the customer', 'Geht zurück an den Gast');
  }
  return cash
      ? context.tr('Pays cash', 'Zahlt bar')
      : context.tr('Paid with ${order.pay.label(context)}', 'Bezahlt mit ${order.pay.label(context)}');
}

String ageText(BuildContext context, int age) => context.tr('$age+, check ID', 'Ab $age, Ausweis prüfen');

/// The food still needs facts before the restaurant may go live.
bool needsFacts(Dish dish) =>
    dish.allergens == null ||
    (dish.origin == null && dish.allergens!.any(const {'fish', 'crustaceans', 'molluscs'}.contains));

const allergenNames = {
  'gluten': Txt('Gluten', 'Gluten'),
  'crustaceans': Txt('Crustaceans', 'Krebstiere'),
  'egg': Txt('Egg', 'Ei'),
  'fish': Txt('Fish', 'Fisch'),
  'peanuts': Txt('Peanuts', 'Erdnüsse'),
  'soy': Txt('Soy', 'Soja'),
  'milk': Txt('Milk', 'Milch'),
  'nuts': Txt('Nuts', 'Nüsse'),
  'celery': Txt('Celery', 'Sellerie'),
  'mustard': Txt('Mustard', 'Senf'),
  'sesame': Txt('Sesame', 'Sesam'),
  'sulphites': Txt('Sulphites', 'Sulfite'),
  'lupin': Txt('Lupin', 'Lupinen'),
  'molluscs': Txt('Molluscs', 'Weichtiere'),
};
