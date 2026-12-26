import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../basket/basket_line.dart';
import '../common/labels.dart';

/// What was ordered: number, name with options, price.
class OrderLines extends StatelessWidget {
  const OrderLines(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final line in order.lines)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 26),
                  child: Text(
                    '${line.quantity}',
                    style: GText.number.copyWith(
                      height: 1.4,
                      color: context.palette.accent,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.dish.name.of(context), style: GText.body),
                      LineDetails(line),
                    ],
                  ),
                ),
                const SizedBox(width: GSpace.m),
                Text(
                  chf(line.total),
                  style: GText.number.copyWith(
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// The age check at the door failed: what happens with the money.
class KeptNote extends StatelessWidget {
  const KeptNote(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) => GCard(
    color: context.palette.waitSoft,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.badge_outlined),
        const SizedBox(width: GSpace.m),
        Expanded(
          child: Text(
            context.tr(
              'The alcohol went back because there was no valid ID. You get ${amount(order.refund)} back.',
              'Der Alkohol ging zurück, weil kein gültiger Ausweis da war. Du bekommst ${amount(order.refund)} zurück.',
            ),
            style: GText.small,
          ),
        ),
      ],
    ),
  );
}
