import '../../../core/format.dart';
import '../../../ui/kit.dart';

/// Five stars to tap, for the food or for the delivery as a service.
class Stars extends StatelessWidget {
  const Stars({
    super.key,
    required this.question,
    required this.value,
    required this.onChanged,
  });

  final String question;
  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(question, style: GText.bodyStrong),
      Row(
        children: [
          for (var i = 1; i <= 5; i++)
            GTap(
              onTap: () => onChanged(i),
              label: context.tr('$question $i of 5', '$question $i von 5'),
              selected: value == i,
              shrink: true,
              builder: (context, _) => Container(
                width: 48,
                height: 48,
                alignment: Alignment.centerLeft,
                child: Icon(
                  i <= (value ?? 0)
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 38,
                  color: i <= (value ?? 0)
                      ? GColors.gold
                      : const Color(0xFFB6BDCB),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Both questions for a finished order.
class RateOrder extends StatelessWidget {
  const RateOrder({
    super.key,
    required this.restaurant,
    required this.delivered,
    required this.food,
    required this.delivery,
    required this.onFood,
    required this.onDelivery,
  });

  final String restaurant;

  /// False for orders the customer collected.
  final bool delivered;
  final int? food;
  final int? delivery;
  final ValueChanged<int> onFood;
  final ValueChanged<int> onDelivery;

  @override
  Widget build(BuildContext context) {
    final done = food != null && (delivery != null || !delivered);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stars(
          question: context.tr('How was the food?', 'Wie war das Essen?'),
          value: food,
          onChanged: onFood,
        ),
        if (delivered) ...[
          const SizedBox(height: GSpace.m),
          Stars(
            question: context.tr(
              'How was the delivery?',
              'Wie war die Lieferung?',
            ),
            value: delivery,
            onChanged: onDelivery,
          ),
        ],
        if (done)
          Padding(
            padding: const EdgeInsets.only(top: GSpace.s),
            child: Text(
              context.tr(
                'Thank you, $restaurant sees your stars.',
                'Danke, $restaurant sieht deine Sterne.',
              ),
              style: GText.small.secondary(context),
            ),
          ),
      ],
    );
  }
}
