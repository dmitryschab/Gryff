import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';

IconData payIcon(PayWith pay) => switch (pay) {
  PayWith.twint => Icons.qr_code_2_rounded,
  PayWith.card => Icons.credit_card_rounded,
  PayWith.applePay || PayWith.googlePay => Icons.contactless_outlined,
  PayWith.cash => Icons.payments_outlined,
};

Future<void> choosePayment(BuildContext context) => showGSheet<void>(
  context,
  title: context.tr('How do you pay?', 'Wie zahlst du?'),
  padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
  builder: (context) {
    final store = GryffScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final pay in PayWith.values)
          GRadioRow(
            title: pay.label(context),
            subtitle: pay == PayWith.cash
                ? context.tr(
                    'To the courier or at the counter',
                    'Beim Kurier oder an der Theke',
                  )
                : null,
            selected: store.payWith == pay,
            onTap: () {
              store.update(() => store.payWith = pay);
              Navigator.of(context).pop();
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Text(
            context.tr(
              'This is a demo. No money moves, whatever you choose.',
              'Das ist eine Demo. Es fliesst kein Geld, egal was du wählst.',
            ),
            style: GText.small.secondary(context),
          ),
        ),
      ],
    );
  },
);
