import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../words.dart';

const _reasons = [
  Txt('The kitchen is too busy right now', 'Die Küche ist gerade voll'),
  Txt('A dish is sold out', 'Ein Gericht ist ausverkauft'),
  Txt('We close soon', 'Wir schliessen bald'),
  Txt('The way is too far for us', 'Der Weg ist für uns zu weit'),
];

/// Asks why, because the customer reads the reason.
Future<void> showDecline(BuildContext context, Order order) {
  final reason = ValueNotifier<Txt?>(null);
  final name = shortName(order.customer);
  return showGSheet<void>(
    context,
    title: context.tr('Why not this time?', 'Warum geht es nicht?'),
    padding: const EdgeInsets.only(bottom: 8),
    builder: (context) => ValueListenableBuilder(
      valueListenable: reason,
      builder: (context, value, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              order.pay == PayWith.cash
                  ? context.tr('$name reads the reason right away.', '$name sieht den Grund sofort.')
                  : context.tr(
                      '$name reads the reason and gets the money back.',
                      '$name sieht den Grund und bekommt das Geld zurück.',
                    ),
              style: GText.body.secondary(context),
            ),
          ),
          for (final r in _reasons)
            GRadioRow(title: r.of(context), selected: r == value, onTap: () => reason.value = r),
        ],
      ),
    ),
    footer: (context) => ValueListenableBuilder(
      valueListenable: reason,
      builder: (context, value, _) => GButton(
        context.tr('Decline order', 'Bestellung ablehnen'),
        kind: GButtonKind.danger,
        onPressed: value == null
            ? null
            : () {
                GryffScope.read(context).decline(order, value);
                Navigator.of(context).pop();
              },
      ),
    ),
  );
}
