import '../../../core/brand.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../widgets/outside_sheet.dart';
import '../words.dart';
import 'order_items.dart';

double partnerPriceOf(Order order) => Pricing.partnerPrice(order.meters);

/// The receipt for the books of the restaurant, with the VAT inside.
Future<void> showReceipt(BuildContext context, Order order) => showGSheet<void>(
  context,
  title: context.tr('Receipt ${order.number}', 'Beleg ${order.number}'),
  builder: (context) {
    final r = GryffScope.read(context).restaurant(order.restaurantId);
    final small = GText.small.secondary(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr('Sold by ${r.name}', 'Verkauft von ${r.name}'), style: GText.bodyStrong),
        Text(r.address, style: small),
        Text(
          context.tr(
            'Legal name and VAT number: still missing',
            'Firmenname und MWST-Nummer: fehlen noch',
          ),
          style: small,
        ),
        Text('${_date(order.placedAt)}, ${clock(order.placedAt)}', style: small),
        const Divider(height: 28),
        OrderItems(order, prices: true),
        const Divider(height: 28),
        _Sum(context.tr('Dishes', 'Gerichte'), order.subtotal),
        if (order.deliveryFee > 0) _Sum(context.tr('Delivery fee', 'Liefergebühr'), order.deliveryFee),
        if (order.smallOrderFee > 0)
          _Sum(context.tr('Small order fee', 'Kleinmengenzuschlag'), order.smallOrderFee),
        if (order.tip > 0) _Sum(context.tr('Tip', 'Trinkgeld'), order.tip),
        if (order.refund > 0)
          _Sum(context.tr('Refund for alcohol', 'Rückzahlung für Alkohol'), -order.refund),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text(context.tr('Total', 'Total'), style: GText.heading)),
            Text(chf(order.total - order.refund), style: GText.title),
          ],
        ),
        const SizedBox(height: 4),
        Text(payText(context, order), style: small),
        const Divider(height: 28),
        Text(context.tr('VAT in the total', 'MWST im Total enthalten'), style: GText.bodyStrong),
        for (final MapEntry(key: rate, value: amount) in order.vatIncluded.entries)
          _Sum('${(rate * 100).toStringAsFixed(1)} %', amount),
        if (order.tip > 0)
          Text(context.tr('The tip carries no VAT.', 'Auf dem Trinkgeld liegt keine MWST.'), style: small),
      ],
    );
  },
  footer: (context) => GButton(
    context.tr('Send by email', 'Per Mail senden'),
    kind: GButtonKind.soft,
    icon: Icons.mail_outline_rounded,
    onPressed: () => showOutside(
      context,
      title: context.tr('Send the receipt', 'Beleg senden'),
      icon: Icons.mail_outline_rounded,
      message: context.tr(
        'In the finished app the receipt goes to your office address as a PDF.',
        'In der fertigen App geht der Beleg als PDF an deine Büroadresse.',
      ),
    ),
  ),
);

String _date(DateTime t) => '${t.day}.${t.month}.${t.year}';

class _Sum extends StatelessWidget {
  const _Sum(this.label, this.amount);

  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label, style: GText.body)),
        const SizedBox(width: 12),
        Text(chf(amount), style: GText.number),
      ],
    ),
  );
}

/// What the printer puts on the bag. It is no receipt, so it names no VAT.
Future<void> showSlip(BuildContext context, Order order) => showGSheet<void>(
  context,
  title: context.tr('Slip for the bag', 'Zettel für die Tasche'),
  padding: EdgeInsets.zero,
  builder: (context) => Container(
    color: GColors.mist,
    padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
    alignment: Alignment.center,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: ClipPath(clipper: const _TornEdge(), child: _Slip(order)),
    ),
  ),
  footer: (context) => GButton(
    context.tr('Print', 'Drucken'),
    icon: Icons.print_outlined,
    onPressed: () => showOutside(
      context,
      title: context.tr('Print the slip', 'Zettel drucken'),
      icon: Icons.print_outlined,
      message: context.tr(
        'In the finished app the printer in your kitchen prints this slip.',
        'In der fertigen App druckt der Bondrucker in deiner Küche diesen Zettel.',
      ),
    ),
  ),
);

class _Slip extends StatelessWidget {
  const _Slip(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final r = GryffScope.read(context).restaurant(order.restaurantId);
    final place = order.place;
    return Container(
      color: GColors.paper,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(r.name, style: GText.bodyStrong),
          Text(order.number, style: GText.bigNumber.copyWith(fontSize: 64)),
          Text(shortName(order.customer), style: GText.heading),
          if (order.pickup)
            Text(context.tr('Pickup', 'Abholung'), style: GText.body)
          else ...[
            Text(place.line, style: GText.body),
            if (townOf(place) case final town?) Text(town, style: GText.body),
            if (place.hint.isNotEmpty) Text(hintOf(context, place), style: GText.body),
          ],
          const _Dashes(),
          OrderItems(order),
          if (order.kitchenNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(order.kitchenNote, style: GText.bodyStrong),
          ],
          const _Dashes(),
          if (order.minAge > 0) Text(ageText(context, order.minAge), style: GText.bodyStrong),
          Text(
            order.pay == PayWith.cash
                ? context.tr('Collect ${chf(order.total)} in cash', '${chf(order.total)} bar kassieren')
                : context.tr('Already paid', 'Schon bezahlt'),
            style: GText.bodyStrong,
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'Not a receipt. ${Brand.name}, ${Brand.city}',
              'Kein Beleg. ${Brand.name}, ${Brand.city}',
            ),
            style: GText.small.secondary(context),
          ),
        ],
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: [
        for (var i = 0; i < 28; i++)
          Expanded(child: Container(height: 1.5, color: i.isEven ? GColors.slate : null)),
      ],
    ),
  );
}

/// The zigzag where the paper was torn off.
class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  @override
  Path getClip(Size size) {
    const tooth = 8.0;
    final n = (size.width / tooth / 2).round();
    final step = size.width / n / 2;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height);
    for (var i = 1; i <= n * 2; i++) {
      path.lineTo(size.width - i * step, i.isOdd ? size.height - tooth : size.height);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge oldClipper) => false;
}
