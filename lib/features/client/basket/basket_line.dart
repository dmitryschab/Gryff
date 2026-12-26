import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import '../common/nav.dart';

/// One line of the basket with its quantity.
class BasketLine extends StatelessWidget {
  const BasketLine({super.key, required this.line, required this.soldOut});

  final Line line;
  final bool soldOut;

  void _set(BuildContext context, int quantity) {
    final store = GryffScope.read(context);
    store.setQuantity(line, quantity);
    if (store.basket.isEmpty) forgetNotes(store);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (line.dish.image != null) ...[
            Opacity(
              opacity: soldOut ? 0.4 : 1,
              child: PlateImage(line.dish.image, size: 72),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.dish.name.of(context), style: GText.bodyStrong),
                LineDetails(line),
                if (line.dish.alcohol > 0)
                  Text(
                    ageLabel(context, line.dish.alcohol),
                    style: GText.small.secondary(context),
                  ),
                if (soldOut)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: StatusTag(
                      context.tr('Sold out today', 'Heute ausverkauft'),
                      tone: GTone.bad,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text(chf(line.total), style: GText.number)),
                    QuantityStepper(
                      value: line.quantity,
                      max: soldOut ? line.quantity : 20,
                      onChanged: (value) => _set(context, value),
                      onRemove: () => _set(context, 0),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Options and note below the name of a dish.
class LineDetails extends StatelessWidget {
  const LineDetails(this.line, {super.key});

  final Line line;

  @override
  Widget build(BuildContext context) {
    final style = GText.small.secondary(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line.picks.isNotEmpty)
          Text(
            line.picks.map((p) => p.name.of(context)).join(', '),
            style: style,
          ),
        if (line.note.isNotEmpty)
          Text(
            context.tr('Note: ${line.note}', 'Bemerkung: ${line.note}'),
            style: style,
          ),
      ],
    );
  }
}
