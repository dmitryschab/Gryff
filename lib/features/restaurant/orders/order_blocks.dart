import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../widgets/outside_sheet.dart';
import '../widgets/page_frame.dart';
import '../words.dart';
import 'order_items.dart';
import 'order_papers.dart';

/// One card of the page with an optional title.
class OrderBlock extends StatelessWidget {
  const OrderBlock({super.key, this.title, required this.child, this.padding = const EdgeInsets.all(20)});

  final String? title;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: GCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Semantics(header: true, child: Text(title!, style: GText.subheading)),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    ),
  );
}

class OrderDishes extends StatelessWidget {
  const OrderDishes(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) => OrderBlock(
    title: context.tr('Dishes', 'Gerichte'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderItems(order, prices: true),
        KitchenNote(order),
        const Divider(height: 28),
        if (order.refund > 0) ...[
          Row(
            children: [
              Expanded(
                child: Text(context.tr('Refund for alcohol', 'Rückzahlung für Alkohol'), style: GText.body),
              ),
              const SizedBox(width: 12),
              Text(chf(-order.refund), style: GText.number),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Row(
          children: [
            Expanded(child: Text(payText(context, order), style: GText.body)),
            Text(chf(order.total - order.refund), style: GText.subheading),
          ],
        ),
        if (_extras(context) case final extras when extras.isNotEmpty)
          Text(extras, style: GText.small.secondary(context)),
      ],
    ),
  );

  /// What the total holds besides the dishes.
  String _extras(BuildContext context) {
    final parts = [
      if (order.deliveryFee > 0) '${context.tr('delivery', 'Lieferung')} ${chf(order.deliveryFee)}',
      if (order.smallOrderFee > 0)
        '${context.tr('small order fee', 'Kleinmengenzuschlag')} ${chf(order.smallOrderFee)}',
      if (order.tip > 0) '${context.tr('tip', 'Trinkgeld')} ${chf(order.tip)}',
    ];
    return parts.isEmpty ? '' : '${context.tr('With', 'Mit')} ${parts.map(tight).join(', ')}';
  }
}

class OrderCustomer extends StatelessWidget {
  const OrderCustomer(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final name = shortName(order.customer);
    return OrderBlock(
      title: context.tr('Customer', 'Gast'),
      padding: const EdgeInsets.fromLTRB(20, 20, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: GText.bodyStrong),
                if (order.pickup)
                  Text(context.tr('Picks it up here', 'Holt selbst ab'), style: GText.body)
                else ...[
                  Text(order.place.line, style: GText.body),
                  if (townOf(order.place) case final town?) Text(town, style: GText.body),
                  if (order.place.hint.isNotEmpty) Text(hintOf(context, order.place), style: GText.body),
                  if (order.courierNote.isNotEmpty) Text(order.courierNote, style: GText.body),
                  if (order.leaveAtDoor && order.minAge == 0)
                    Text(context.tr('Leave it at the door', 'Vor die Tür stellen'), style: GText.body),
                ],
                if (order.minAge > 0)
                  Text(ageText(context, order.minAge), style: GText.bodyStrong.tint(GColors.brickDeep)),
              ],
            ),
          ),
          GIconButton(
            Icons.call_rounded,
            kind: GIconButtonKind.soft,
            label: context.tr('Call $name', '$name anrufen'),
            onPressed: () => showCall(context, name: name, phone: order.phone),
          ),
        ],
      ),
    );
  }
}

class OrderPapers extends StatelessWidget {
  const OrderPapers(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: RowCard(
      children: [
        GRow(
          icon: Icons.receipt_outlined,
          title: context.tr('Receipt with VAT', 'Beleg mit MWST'),
          onTap: () => showReceipt(context, order),
        ),
        GRow(
          icon: Icons.shopping_bag_outlined,
          title: context.tr('Slip for the bag', 'Zettel für die Tasche'),
          onTap: () => showSlip(context, order),
        ),
      ],
    ),
  );
}
