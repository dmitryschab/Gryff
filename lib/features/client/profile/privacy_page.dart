import '../../../core/format.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/sheets.dart';

/// What the customer decides about their own data.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  Future<void> _download(BuildContext context) async {
    final yes = await showGDialog(
      context,
      title: context.tr('Download your data?', 'Deine Daten herunterladen?'),
      message: context.tr(
        'You get one file with your details, addresses and orders.',
        'Du bekommst eine Datei mit deinen Angaben, Adressen und Bestellungen.',
      ),
      confirmLabel: context.tr('Get the file', 'Datei holen'),
    );
    if (!yes || !context.mounted) return;
    await showOutside(
      context,
      icon: Icons.download_rounded,
      title: context.tr('Your data', 'Deine Daten'),
      text: context.tr(
        'This is a demo, so there is no file. In the finished app it arrives by email.',
        'Das ist eine Demo, darum gibt es keine Datei. In der fertigen App kommt sie per Mail.',
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final yes = await showGDialog(
      context,
      title: context.tr('Delete your account?', 'Dein Konto löschen?'),
      message: context.tr(
        'Your details, addresses and favourites are deleted. This cannot be undone.',
        'Deine Angaben, Adressen und Favoriten werden gelöscht. Das lässt sich nicht rückgängig machen.',
      ),
      confirmLabel: context.tr('Delete account', 'Konto löschen'),
      cancelLabel: context.tr('Keep it', 'Behalten'),
      danger: true,
    );
    if (!yes || !context.mounted) return;
    await showOutside(
      context,
      icon: Icons.person_off_outlined,
      title: context.tr('Account', 'Konto'),
      text: context.tr(
        'This is a demo, so Sam stays. In the finished app your account would be gone now and you would be back at the start.',
        'Das ist eine Demo, darum bleibt Sam. In der fertigen App wäre dein Konto jetzt weg und du wieder am Anfang.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: Center(
          child: GIconButton(
            Icons.arrow_back_rounded,
            label: context.tr('Back', 'Zurück'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        titleSpacing: 0,
        title: Text(context.tr('Your data', 'Deine Daten')),
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Text(
              context.tr(
                'The restaurant and whoever brings your food get only what they need for your order.',
                'Das Restaurant und wer dein Essen bringt, bekommen nur, was sie für deine Bestellung brauchen.',
              ),
              style: GText.body.secondary(context),
            ),
          ),
          GSwitchRow(
            title: context.tr('News by email', 'Neuigkeiten per Mail'),
            subtitle: context.tr(
              'New restaurants in Basel, at most once a week',
              'Neue Restaurants in Basel, höchstens einmal pro Woche',
            ),
            value: store.marketing,
            onChanged: (value) => store.update(() => store.marketing = value),
          ),
          const Divider(indent: 20, endIndent: 20),
          GRow(
            icon: Icons.download_rounded,
            title: context.tr('Download my data', 'Meine Daten herunterladen'),
            onTap: () => _download(context),
          ),
          GRow(
            icon: Icons.lock_outline_rounded,
            title: context.tr('Privacy notice', 'Datenschutzerklärung'),
            onTap: () => showLegal(context, LegalText.privacy),
          ),
          GRow(
            icon: Icons.delete_outline_rounded,
            title: context.tr('Delete my account', 'Mein Konto löschen'),
            danger: true,
            onTap: () => _delete(context),
          ),
        ],
      ),
    );
  }
}
