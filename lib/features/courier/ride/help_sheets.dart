import '../../../core/brand.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/words.dart';
import '../profile/employer_card.dart';

/// Calls leave the app, so the mock says what would happen.
Future<void> showCallSheet(BuildContext context, String name, {bool hidden = false}) => showGSheet<void>(
  context,
  title: context.tr('Call $name', '$name anrufen'),
  builder: (context) => Text(
    hidden
        ? context.tr(
            'This is a demo, so nothing rings. In the finished app the call runs through ${Brand.name}, so neither of you sees the other number. It works until the food is delivered.',
            'Das ist eine Demo, darum klingelt nichts. In der fertigen App läuft der Anruf über ${Brand.name}, darum sieht niemand die Nummer des anderen. Das geht, bis das Essen geliefert ist.',
          )
        : context.tr(
            'This is a demo, so nothing rings. In the finished app you call $name from here and the map keeps running.',
            'Das ist eine Demo, darum klingelt nichts. In der fertigen App rufst du $name von hier aus an und die Karte läuft weiter.',
          ),
    style: GText.body,
  ),
  footer: (context) => GButton(
    context.tr('Close', 'Schliessen'),
    size: GButtonSize.large,
    onPressed: () => Navigator.of(context).pop(),
  ),
);

enum _Problem { kitchen, place, door, nobody, food, accident, control, giveBack }

/// Few choices that fit the moment, each with one clear way on.
Future<void> showProblemSheet(BuildContext context, Order order, {required VoidCallback onGiveBack}) async {
  final before = order.kitchen != KitchenState.handedOver;
  final choices = before
      ? const [_Problem.kitchen, _Problem.place, _Problem.accident, _Problem.control, _Problem.giveBack]
      : const [_Problem.nobody, _Problem.door, _Problem.food, _Problem.accident, _Problem.control];
  final picked = await showGSheet<_Problem>(
    context,
    title: context.tr('What is wrong?', 'Was ist los?'),
    padding: const EdgeInsets.only(bottom: 12),
    builder: (context) => GRowGroup(
      indent: 58,
      children: [
        for (final choice in choices)
          GRow(
            icon: _icon(choice),
            title: _title(context, choice),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            onTap: () => Navigator.of(context).pop(choice),
          ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked == _Problem.control) {
    final me = GryffScope.read(context).me;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ControlPage(courier: me)));
    return;
  }
  await _showHelp(context, order, picked, onGiveBack);
}

IconData _icon(_Problem choice) => switch (choice) {
  _Problem.kitchen => Icons.soup_kitchen_outlined,
  _Problem.place => Icons.storefront_outlined,
  _Problem.door => Icons.wrong_location_outlined,
  _Problem.nobody => Icons.doorbell_outlined,
  _Problem.food => Icons.takeout_dining_outlined,
  _Problem.accident => Icons.car_crash_outlined,
  _Problem.control => Icons.local_police_outlined,
  _Problem.giveBack => Icons.undo_rounded,
};

String _title(BuildContext context, _Problem choice) => switch (choice) {
  _Problem.kitchen => context.tr('The kitchen takes too long', 'Die Küche braucht zu lange'),
  _Problem.place => context.tr('I cannot find the restaurant', 'Ich finde das Restaurant nicht'),
  _Problem.door => context.tr('I cannot find the address', 'Ich finde die Adresse nicht'),
  _Problem.nobody => context.tr('Nobody answers the door', 'Niemand öffnet'),
  _Problem.food => context.tr('Something spilled or is missing', 'Etwas ist ausgelaufen oder fehlt'),
  _Problem.accident => context.tr('Breakdown or accident', 'Panne oder Unfall'),
  _Problem.control => context.tr('Police or other check', 'Polizei oder andere Kontrolle'),
  _Problem.giveBack => context.tr('Give the delivery back', 'Lieferung zurückgeben'),
};

Future<void> _showHelp(BuildContext context, Order order, _Problem choice, VoidCallback onGiveBack) {
  final store = GryffScope.read(context);
  final restaurant = store.restaurant(order.restaurantId);
  final employer = store.employerOf(store.me);
  final before = order.kitchen != KitchenState.handedOver;
  final place = order.place;
  final door = [doorOf(place), townOf(place), if (place.hint.isNotEmpty) hintOf(context, place)].join(', ');
  final text = switch (choice) {
    _Problem.kitchen => context.tr(
      'Waiting is working time. If it does not suit you, give the delivery back.',
      'Warten ist Arbeitszeit. Wenn es für dich nicht geht, gib die Lieferung zurück.',
    ),
    _Problem.place => context.tr(
      '${restaurant.address}. If you stand there and see no door, call the restaurant.',
      '${restaurant.address}. Wenn du dort bist und keinen Eingang siehst, ruf das Restaurant an.',
    ),
    _Problem.door => context.tr(
      '$door. If that does not help, call.',
      '$door. Wenn das nicht hilft, ruf an.',
    ),
    _Problem.nobody => context.tr(
      'Ring once more, then call. If nobody answers for five minutes, call ${restaurant.name}. They decide what happens to the food.',
      'Klingle nochmals, dann ruf an. Wenn sich fünf Minuten niemand meldet, ruf ${restaurant.name} an. Dort wird entschieden, was mit dem Essen passiert.',
    ),
    _Problem.food => context.tr(
      'Call ${restaurant.name}. They cook it again or pay the customer back.',
      'Ruf ${restaurant.name} an. Dort wird neu gekocht oder der Kundschaft Geld zurückgegeben.',
    ),
    _Problem.accident => context.tr(
      'You come first, the food does not matter. Ambulance 144, police 117. Then call $employer.',
      'Du bist wichtiger als das Essen. Sanität 144, Polizei 117. Dann ruf $employer an.',
    ),
    // Opens the employer card instead of a sheet.
    _Problem.control => '',
    _Problem.giveBack => context.tr(
      'Somebody else takes over. It has no consequences for you.',
      'Jemand anders übernimmt. Für dich hat das keine Folgen.',
    ),
  };
  final who = switch (choice) {
    _Problem.place || _Problem.food => restaurant.name,
    _Problem.door || _Problem.nobody => order.customer,
    _Problem.accident => employer,
    _ => null,
  };
  final canGiveBack = before && (who == null || choice == _Problem.accident);
  return showGSheet<void>(
    context,
    title: _title(context, choice),
    builder: (_) => Text(text, style: GText.subheading.copyWith(fontWeight: FontWeight.w500, height: 1.4)),
    footer: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (who != null)
          GButton(
            context.tr('Call $who', '$who anrufen'),
            icon: Icons.call_rounded,
            size: GButtonSize.large,
            onPressed: () {
              Navigator.of(sheet).pop();
              showCallSheet(context, who, hidden: who == order.customer);
            },
          ),
        if (canGiveBack) ...[
          if (who != null) const SizedBox(height: GSpace.m),
          GButton(
            context.tr('Give the delivery back', 'Lieferung zurückgeben'),
            size: GButtonSize.large,
            kind: who == null ? GButtonKind.primary : GButtonKind.soft,
            onPressed: () {
              Navigator.of(sheet).pop();
              onGiveBack();
            },
          ),
        ],
        const SizedBox(height: GSpace.m),
        GButton(
          context.tr('Carry on', 'Weitermachen'),
          size: GButtonSize.large,
          kind: GButtonKind.soft,
          onPressed: () => Navigator.of(sheet).pop(),
        ),
      ],
    ),
  );
}
