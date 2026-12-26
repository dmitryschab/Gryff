import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../basket/basket_page.dart';
import '../basket/preview.dart';
import '../basket/price_list.dart';
import '../common/labels.dart';
import '../common/nav.dart';
import '../common/sheets.dart';
import '../tracking/order_story.dart';
import '../tracking/stars.dart';
import 'order_lines.dart';

/// A finished order: the receipt, the stars and the way to order it again.
class OrderPage extends StatelessWidget {
  const OrderPage({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final order = store.order(orderId);
    if (order == null) return const Scaffold();
    final r = store.restaurant(order.restaurantId);
    final done = order.end == OrderEnd.open;
    return Scaffold(
      appBar: AppBar(
        leading: Center(
          child: GIconButton(
            Icons.arrow_back_rounded,
            label: context.tr('Back', 'Zurück'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(
          context.tr('Order ${order.number}', 'Bestellung ${order.number}'),
        ),
        titleSpacing: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                FitWords(child: Text(r.name, style: GText.display)),
                const SizedBox(height: 4),
                Text(
                  '${OrderStory.of(context, store, order).title} '
                  '${dayLabel(context, order.deliveredAt ?? order.placedAt, store.now(), inside: true)}',
                  style: GText.body.secondary(context),
                ),
                if (order.endReason != null)
                  Text(order.endReason!.of(context), style: GText.body),
                if (order.alcoholKept) ...[
                  const SizedBox(height: GSpace.l),
                  KeptNote(order),
                ],
                if (done) ...[
                  const SizedBox(height: GSpace.xl),
                  RateOrder(
                    restaurant: r.name,
                    delivered: !order.pickup,
                    food: order.foodStars,
                    delivery: order.deliveryStars,
                    onFood: (v) => store.rate(order, food: v),
                    onDelivery: (v) => store.rate(order, delivery: v),
                  ),
                  const SizedBox(height: GSpace.xl),
                  _Receipt(order: order, restaurant: r),
                  const SizedBox(height: GSpace.s),
                  _Actions(r),
                ],
              ],
            ),
          ),
          BottomAction(
            child: GButton(
              context.tr('Order again', 'Nochmals bestellen'),
              onPressed: () => orderAgain(context, order),
            ),
          ),
        ],
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.order, required this.restaurant});

  final Order order;
  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final quiet = GText.small.secondary(context);
    return GCard(
      outlined: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Receipt', 'Beleg'), style: GText.heading),
          const SizedBox(height: GSpace.s),
          Text(
            context.tr(
              'Seller: ${restaurant.name}',
              'Verkäufer: ${restaurant.name}',
            ),
            style: GText.smallStrong,
          ),
          Text(restaurant.address, style: quiet),
          Text(
            order.pickup
                ? 'Take-away'
                : context.tr(
                    'Home delivery without service',
                    'Hauslieferung ohne Service',
                  ),
            style: quiet,
          ),
          if (!order.pickup)
            Text(
              '${streetOf(order.place)}, ${townOf(order.place)}',
              style: quiet,
            ),
          const Divider(height: 28),
          OrderLines(order),
          const Divider(height: 28),
          PriceList(order, showVat: false),
          const SizedBox(height: GSpace.l),
          _Vat(order),
          const SizedBox(height: GSpace.m),
          Text(
            order.pay == PayWith.cash
                ? context.tr('Paid in cash', 'Bar bezahlt')
                : context.tr(
                    'Paid with ${order.pay.label(context)}',
                    'Bezahlt mit ${order.pay.label(context)}',
                  ),
            style: quiet,
          ),
          if (order.refund > 0) ...[
            const Divider(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Paid back for alcohol', 'Rückzahlung Alkohol'),
                    style: GText.body.tint(p.good),
                  ),
                ),
                Text(chf(-order.refund), style: GText.number.tint(p.good)),
              ],
            ),
            PriceLine(
              context.tr('You paid in the end', 'Am Ende bezahlt'),
              order.total - order.refund,
            ),
          ],
        ],
      ),
    );
  }
}

/// Rate, amount with VAT, VAT. The tip carries none and stays out.
class _Vat extends StatelessWidget {
  const _Vat(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final style = GText.small
        .secondary(context)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    TableRow row(String a, String b, String c) => TableRow(
      children: [
        Text(a, style: style),
        Text(b, style: style, textAlign: TextAlign.end),
        Text(c, style: style, textAlign: TextAlign.end),
      ],
    );
    return Table(
      columnWidths: const {0: FlexColumnWidth(0.8)},
      children: [
        row(
          context.tr('VAT rate', 'MWST-Satz'),
          context.tr('Amount', 'Betrag'),
          context.tr('VAT in it', 'MWST darin'),
        ),
        for (final MapEntry(key: rate, value: vat) in vatOf(order).entries)
          if (vat > 0.004)
            row(percent(rate), chf(vat * (1 + rate) / rate), chf(vat)),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions(this.restaurant);

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) => GRowGroup(
    indent: 38,
    children: [
      GRow(
        icon: Icons.mail_outline_rounded,
        title: context.tr('Send the receipt by mail', 'Beleg per Mail senden'),
        padding: const EdgeInsets.symmetric(vertical: 10),
        onTap: () => showOutside(
          context,
          icon: Icons.mail_outline_rounded,
          title: context.tr('Receipt by mail', 'Beleg per Mail'),
          text: context.tr(
            'This is a demo, so no mail is sent. In the finished app the receipt goes to your address as a PDF.',
            'Das ist eine Demo, darum geht keine Mail raus. In der fertigen App kommt der Beleg als PDF an deine Adresse.',
          ),
        ),
      ),
      GRow(
        icon: Icons.help_outline_rounded,
        title: context.tr('Something was wrong', 'Etwas hat nicht gestimmt'),
        padding: const EdgeInsets.symmetric(vertical: 10),
        onTap: () => askRestaurant(context, restaurant),
      ),
    ],
  );
}
