import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../words.dart';
import 'order_page.dart';

/// Finished orders as quiet rows, newest first.
class DoneOrders extends StatelessWidget {
  const DoneOrders(this.orders, {super.key});

  final List<Order> orders;

  @override
  Widget build(BuildContext context) => GCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: GRowGroup(
      indent: 16,
      children: [
        for (final o in orders.reversed)
          GRow(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            title: '${o.number}  ${shortName(o.customer)}',
            subtitle: _end(context, o),
            value: o.end == OrderEnd.open ? chf(o.total - o.refund) : null,
            onTap: () => openOrder(context, o),
          ),
      ],
    ),
  );

  String _end(BuildContext context, Order o) {
    final at = clock(o.events.last.at);
    return switch (o.end) {
      OrderEnd.declined => context.tr('Declined at $at', 'Um $at abgelehnt'),
      OrderEnd.cancelled => context.tr('Cancelled by the customer at $at', 'Um $at vom Gast storniert'),
      OrderEnd.open =>
        o.pickup
            ? context.tr('Picked up at $at', 'Um $at abgeholt')
            : context.tr('Delivered at $at', 'Um $at geliefert'),
    };
  }
}
