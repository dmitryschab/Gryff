import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../widgets/note_box.dart';
import '../words.dart';

/// The dishes of an order as the kitchen reads them: how many, what, how.
class OrderItems extends StatelessWidget {
  const OrderItems(this.order, {super.key, this.large = false, this.prices = false, this.limit});

  final Order order;

  /// For reading from one metre.
  final bool large;
  final bool prices;

  /// Shows only this many dishes and says how many more there are.
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final shown = limit == null ? order.lines : order.lines.take(limit!).toList();
    final style = large ? GText.heading : GText.bodyStrong;
    final small = large ? GText.body : GText.small;
    final hidden = order.lines.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, line) in shown.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : (large ? 10 : 6)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: large ? 32 : 26),
                  child: Text(
                    '${line.quantity}',
                    semanticsLabel: '${line.quantity} x',
                    style: style.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.dish.name.of(context), style: style),
                      for (final pick in line.picks) Text(pick.name.of(context), style: small),
                      if (line.note.isNotEmpty)
                        Text(line.note, style: small.copyWith(fontWeight: FontWeight.w700)),
                      if (line.dish.alcohol > 0)
                        Text(
                          ageText(context, line.dish.alcohol),
                          style: small.copyWith(fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                if (prices) ...[const SizedBox(width: 12), Text(chf(line.total), style: GText.number)],
              ],
            ),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              context.tr('and $hidden more', 'und noch $hidden'),
              // Large items lie on the colour of the restaurant, where grey is hard to read.
              style: large ? small : small.secondary(context),
            ),
          ),
      ],
    );
  }
}

/// The customer's wish for the kitchen, or nothing.
class KitchenNote extends StatelessWidget {
  const KitchenNote(this.order, {super.key, this.top = 12, this.onPlate = false});

  final Order order;
  final double top;
  final bool onPlate;

  @override
  Widget build(BuildContext context) => order.kitchenNote.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: EdgeInsets.only(top: top),
          child: NoteBox(
            order.kitchenNote,
            icon: Icons.chat_bubble_outline_rounded,
            tone: onPlate ? GTone.strong : GTone.waiting,
            style: GText.bodyStrong,
          ),
        );
}
