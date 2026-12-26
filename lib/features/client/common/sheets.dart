import '../../../core/brand.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';

/// Says what a button does that needs the world outside of the mock.
Future<void> showOutside(
  BuildContext context, {
  required String title,
  required String text,
  required IconData icon,
}) => showGSheet<void>(
  context,
  title: title,
  builder: (context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 28),
      const SizedBox(width: GSpace.l),
      Expanded(child: Text(text, style: GText.body)),
    ],
  ),
  footer: (context) => GButton(
    context.tr('Close', 'Schliessen'),
    kind: GButtonKind.dark,
    onPressed: () => Navigator.of(context).pop(),
  ),
);

/// Asks a restaurant about allergens, origin or anything else. Free.
Future<void> askRestaurant(
  BuildContext context,
  Restaurant r, {
  Dish? dish,
}) => showGSheet<void>(
  context,
  title: context.tr('Ask ${r.name}', '${r.name} fragen'),
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        dish == null
            ? context.tr(
                'Allergens, origin of meat and fish, special wishes: the kitchen knows best. Asking is free.',
                'Allergene, Herkunft von Fleisch und Fisch, besondere Wünsche: Die Küche weiss es am besten. Fragen kostet nichts.',
              )
            : context.tr(
                'Ask about allergens or the origin of “${dish.name.of(context)}” before you order. It is free.',
                'Frag nach Allergenen oder der Herkunft von «${dish.name.of(context)}», bevor du bestellst. Das kostet nichts.',
              ),
        style: GText.body,
      ),
      const SizedBox(height: GSpace.l),
      GRowGroup(
        indent: 38,
        children: [
          GRow(
            icon: Icons.call_rounded,
            title: context.tr('Call', 'Anrufen'),
            subtitle: context.tr(
              'The quickest way during opening hours',
              'Am schnellsten während der Öffnungszeiten',
            ),
            padding: const EdgeInsets.symmetric(vertical: 10),
            onTap: () => showOutside(
              context,
              icon: Icons.call_rounded,
              title: context.tr('Call ${r.name}', '${r.name} anrufen'),
              text: context.tr(
                'This is a demo, so nothing rings. In the finished app your phone calls the kitchen from here.',
                'Das ist eine Demo, darum klingelt nichts. In der fertigen App ruft dein Telefon von hier aus die Küche an.',
              ),
            ),
          ),
          GRow(
            icon: Icons.chat_bubble_rounded,
            title: context.tr('Write a message', 'Nachricht schreiben'),
            subtitle: context.tr(
              'The answer shows up in the app',
              'Die Antwort kommt in die App',
            ),
            padding: const EdgeInsets.symmetric(vertical: 10),
            onTap: () => showOutside(
              context,
              icon: Icons.chat_bubble_rounded,
              title: context.tr('Message', 'Nachricht'),
              text: context.tr(
                'This is a demo, so nothing is sent. In the finished app a chat with ${r.name} opens here.',
                'Das ist eine Demo, darum wird nichts verschickt. In der fertigen App öffnet sich hier ein Chat mit ${r.name}.',
              ),
            ),
          ),
        ],
      ),
    ],
  ),
);

enum LegalText { terms, privacy, imprint }

String legalTitle(BuildContext context, LegalText which) => switch (which) {
  LegalText.terms => context.tr('Terms', 'AGB'),
  LegalText.privacy => context.tr('Privacy', 'Datenschutz'),
  LegalText.imprint => context.tr('Imprint', 'Impressum'),
};

/// Placeholder texts, and they say so.
Future<void> showLegal(BuildContext context, LegalText which) =>
    showGSheet<void>(
      context,
      title: legalTitle(context, which),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusTag(
            context.tr('Placeholder for the demo', 'Platzhalter für die Demo'),
            tone: GTone.waiting,
          ),
          const SizedBox(height: GSpace.m),
          for (final part in _legal(context, which))
            Padding(
              padding: const EdgeInsets.only(bottom: GSpace.m),
              child: Text(part, style: GText.body),
            ),
        ],
      ),
    );

List<String> _legal(BuildContext context, LegalText which) => switch (which) {
  LegalText.terms => [
    context.tr(
      'The restaurant sells you the food and is responsible for it. ${Brand.name} passes your order on.',
      'Das Restaurant verkauft dir das Essen und steht dafür gerade. ${Brand.name} gibt deine Bestellung weiter.',
    ),
    context.tr(
      'You see every price and fee before you order. You can cancel for free until the restaurant accepts.',
      'Du siehst jeden Preis und jede Gebühr, bevor du bestellst. Bis das Restaurant annimmt, kannst du gratis stornieren.',
    ),
    context.tr(
      'Alcohol is only handed over after a look at your ID.',
      'Alkohol gibt es nur nach einem Blick auf deinen Ausweis.',
    ),
    context.tr(
      'The full terms will stand here before the launch.',
      'Vor dem Start stehen hier die vollständigen AGB.',
    ),
  ],
  LegalText.privacy => [
    context.tr(
      'The restaurant sees your name, your address and your order. Whoever brings the food sees the address until it is delivered.',
      'Das Restaurant sieht deinen Namen, deine Adresse und deine Bestellung. Wer das Essen bringt, sieht die Adresse bis zur Übergabe.',
    ),
    context.tr(
      'You get news by email only if you switch it on.',
      'Neuigkeiten per Mail bekommst du nur, wenn du sie einschaltest.',
    ),
    context.tr(
      'This demo keeps everything on this phone and forgets it when you close or reset it. The full privacy notice will stand here before the launch.',
      'Diese Demo behält alles auf diesem Telefon und vergisst es beim Schliessen oder Zurücksetzen. Vor dem Start steht hier die vollständige Datenschutzerklärung.',
    ),
  ],
  LegalText.imprint => [
    context.tr(
      '${Brand.name} is a demo of a delivery app for ${Brand.city}. You cannot really order here yet.',
      '${Brand.name} ist die Demo einer Liefer-App für ${Brand.city}. Echt bestellen kannst du hier noch nicht.',
    ),
    context.tr(
      'Company, address and contact will stand here before the launch.',
      'Vor dem Start stehen hier Firma, Adresse und Kontakt.',
    ),
  ],
};
