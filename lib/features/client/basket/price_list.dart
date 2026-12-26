import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import 'preview.dart';

/// Every amount of an order down to the total. Used for the basket, the
/// checkout, a running order and the receipt.
class PriceList extends StatelessWidget {
  const PriceList(
    this.order, {
    super.key,
    this.explain = false,
    this.showVat = true,
  });

  final Order order;

  /// Says how the small order fee goes away.
  final bool explain;

  /// Off on the receipt, which has a table for it.
  final bool showVat;

  @override
  Widget build(BuildContext context) {
    final r = GryffScope.of(context).restaurant(order.restaurantId);
    final gap = r.minOrder - order.subtotal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PriceLine(context.tr('Dishes', 'Gerichte'), order.subtotal),
        if (order.pickup)
          PriceLine(context.tr('Pickup', 'Abholen'), 0)
        else
          PriceLine(context.tr('Delivery', 'Lieferung'), order.deliveryFee),
        if (order.smallOrderFee > 0) ...[
          PriceLine(
            context.tr('Small order fee', 'Zuschlag kleine Bestellung'),
            order.smallOrderFee,
          ),
          if (explain && gap > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                context.tr(
                  'The minimum at ${r.name} is ${chf(r.minOrder)}. With ${chf(gap)} more the fee goes away.',
                  'Das Minimum bei ${r.name} ist ${chf(r.minOrder)}. Mit ${chf(gap)} mehr fällt der Zuschlag weg.',
                ),
                style: GText.small.secondary(context),
              ),
            ),
        ],
        if (order.tip > 0)
          PriceLine(
            context.tr('Tip for the courier', 'Trinkgeld für den Kurier'),
            order.tip,
          ),
        const Divider(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                context.tr('Total', 'Total'),
                style: GText.subheading,
              ),
            ),
            Text(chf(order.total), style: GText.title),
          ],
        ),
        if (showVat)
          Text(vatText(context, order), style: GText.small.secondary(context)),
      ],
    );
  }
}

/// "VAT included: 2.6% CHF 0.64, 8.1% CHF 0.60"
String vatText(BuildContext context, Order order) {
  final parts = [
    for (final MapEntry(key: rate, value: amount) in vatOf(order).entries)
      if (amount > 0.004) '${percent(rate)} ${chf(amount)}',
  ];
  return '${context.tr('VAT included', 'MWST inbegriffen')}: ${parts.join(', ')}';
}

String percent(double rate) => '${(rate * 100).toStringAsFixed(1)}%';

class PriceLine extends StatelessWidget {
  const PriceLine(this.name, this.amount, {super.key});

  final String name;
  final double amount;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(name, style: GText.body)),
          const SizedBox(width: GSpace.m),
          Text(
            chf(amount),
            style: GText.number.copyWith(
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
}
