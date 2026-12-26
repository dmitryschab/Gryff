import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../dispatch/dispatch_sheet.dart';
import '../words.dart';

/// What the operator can do next with an accepted order. One main action.
class OrderActions extends StatelessWidget {
  const OrderActions(this.order, {super.key, this.top = 0});

  final Order order;
  final double top;

  /// Whether there is anything to do at all.
  static bool any(Order o) =>
      o.needsCourier || Stage.of(o) == Stage.kitchen || (o.pickup && Stage.of(o) == Stage.ready);

  @override
  Widget build(BuildContext context) {
    if (!any(order)) return const SizedBox.shrink();
    final store = GryffScope.read(context);
    final cooking = order.kitchen == KitchenState.cooking;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (order.needsCourier)
            GButton(
              context.tr('Who delivers?', 'Wer liefert?'),
              onPressed: () => showDispatch(context, order),
            ),
          if (order.needsCourier && cooking) const SizedBox(height: 8),
          if (cooking)
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: GButton(
                    context.tr('5 minutes more', '5 Minuten mehr'),
                    kind: GButtonKind.soft,
                    onPressed: () => store.addKitchenTime(order, 5),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: GButton(
                    context.tr('Ready', 'Fertig'),
                    kind: order.needsCourier ? GButtonKind.soft : GButtonKind.primary,
                    onPressed: () => store.markReady(order),
                  ),
                ),
              ],
            ),
          if (order.pickup && order.kitchen == KitchenState.ready)
            GButton(
              context.tr(
                'Hand over to ${shortName(order.customer)}',
                '${shortName(order.customer)} übergeben',
              ),
              onPressed: () => _handOver(context, store),
            ),
        ],
      ),
    );
  }

  Future<void> _handOver(BuildContext context, GryffStore store) async {
    if (order.minAge > 0) {
      final ok = await showGDialog(
        context,
        title: context.tr(
          'Is the customer ${order.minAge} or older?',
          'Ist der Gast mindestens ${order.minAge}?',
        ),
        message: context.tr(
          'Look at an official ID. Without one you keep the alcohol.',
          'Schau dir einen amtlichen Ausweis an. Ohne Ausweis behältst du den Alkohol.',
        ),
        confirmLabel: context.tr('ID checked, hand over', 'Ausweis geprüft, übergeben'),
      );
      if (!ok) return;
    }
    store.handOver(order);
  }
}
