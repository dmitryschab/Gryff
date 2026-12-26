import '../../../core/format.dart';
import '../../../core/seed.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../shell/demo_settings.dart';
import '../address/address_sheet.dart';
import '../basket/payment_sheet.dart';
import '../common/labels.dart';
import '../common/sheets.dart';
import 'privacy_page.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.bottomInset});

  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(bottom: 24 + bottomInset),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: FitWords(
              child: Text(Seed.customerName, style: GText.display),
            ),
          ),
          GRowGroup(
            indent: 58,
            children: [
              GRow(
                icon: Icons.person_outline_rounded,
                title: context.tr('Your details', 'Deine Angaben'),
                onTap: () => _details(context),
              ),
              GRow(
                icon: Icons.place_outlined,
                title: context.tr('Addresses', 'Adressen'),
                subtitle: streetOf(store.address),
                onTap: () => chooseAddress(context),
              ),
              GRow(
                icon: payIcon(store.payWith),
                title: context.tr('Payment', 'Zahlung'),
                value: store.payWith.label(context),
                onTap: () => choosePayment(context),
              ),
            ],
          ),
          SectionHeader(context.tr('Language', 'Sprache')),
          Padding(
            padding: GSpace.page,
            child: GSegmented<Lang>(
              value: store.lang,
              onChanged: (value) => store.update(() => store.lang = value),
              segments: const [
                GSegment(Lang.en, 'English'),
                GSegment(Lang.de, 'Deutsch'),
              ],
            ),
          ),
          SectionHeader(context.tr('Good to know', 'Gut zu wissen')),
          GRowGroup(
            indent: 58,
            children: [
              GRow(
                icon: Icons.lock_outline_rounded,
                title: context.tr('Your data', 'Deine Daten'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PrivacyPage()),
                ),
              ),
              GRow(
                icon: Icons.description_outlined,
                title: legalTitle(context, LegalText.terms),
                onTap: () => showLegal(context, LegalText.terms),
              ),
              GRow(
                icon: Icons.info_outline_rounded,
                title: legalTitle(context, LegalText.imprint),
                onTap: () => showLegal(context, LegalText.imprint),
              ),
              GRow(
                icon: Icons.tune_rounded,
                title: context.tr('Demo settings', 'Demo-Einstellungen'),
                onTap: () => openDemoSettings(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _details(BuildContext context) => showGSheet<void>(
    context,
    title: context.tr('Your details', 'Deine Angaben'),
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (icon, title, text) in [
          (
            Icons.person_outline_rounded,
            Seed.customerName,
            context.tr('Name on your orders', 'Name auf deinen Bestellungen'),
          ),
          (
            Icons.call_outlined,
            '+41 79 000 00 00',
            context.tr(
              'Only for questions about a running order',
              'Nur für Fragen zu einer laufenden Bestellung',
            ),
          ),
          (
            Icons.mail_outline_rounded,
            'sam@example.com',
            context.tr('For receipts', 'Für Belege'),
          ),
        ])
          GRow(
            icon: icon,
            title: title,
            subtitle: text,
            padding: const EdgeInsets.symmetric(vertical: 10),
          ),
        const SizedBox(height: GSpace.s),
        Text(
          context.tr(
            'In the demo everybody is Sam. In the finished app you change your details here.',
            'In der Demo sind alle Sam. In der fertigen App änderst du deine Angaben hier.',
          ),
          style: GText.small.secondary(context),
        ),
      ],
    ),
  );
}
