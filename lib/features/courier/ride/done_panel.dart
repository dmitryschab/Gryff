import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';
import '../parts/road_layout.dart';
import '../parts/words.dart';

/// Thank you. Name and address of the customer are gone already.
class DonePanel extends StatelessWidget {
  const DonePanel({
    super.key,
    required this.courier,
    required this.job,
    required this.onClose,
    this.bringBackTo,
  });

  final Courier courier;
  final DoneJob job;

  /// The restaurant that gets back alcohol nobody could take.
  final String? bringBackTo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = deliveriesLabel(context, courier.done.length);
    return StepPanel(
      action: GButton(
        context.tr('Back to the map', 'Zurück zur Karte'),
        size: GButtonSize.large,
        onPressed: onClose,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FitWords(
            child: Text(
              context.tr('Thank you, ${courier.name}', 'Danke, ${courier.name}'),
              style: GText.display,
            ),
          ),
          const SizedBox(height: GSpace.s),
          Text(
            context.tr('$count today', '$count heute'),
            style: GText.subheading.copyWith(color: p.secondary, fontWeight: FontWeight.w500),
          ),
          if (job.tip > 0) ...[
            const SizedBox(height: GSpace.l),
            Container(
              padding: const EdgeInsets.all(GSpace.l),
              decoration: const BoxDecoration(color: GColors.gold, borderRadius: GRadius.cardAll),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('Tip for you', 'Trinkgeld für dich'), style: GText.bodyStrong.onPlate),
                  Price.big(job.tip, color: GColors.ink),
                ],
              ),
            ),
          ],
          if (bringBackTo case final restaurant?) ...[
            const SizedBox(height: GSpace.l),
            Row(
              children: [
                Icon(Icons.keyboard_return_rounded, size: 26, color: p.accent),
                const SizedBox(width: GSpace.m),
                Expanded(
                  child: Text(
                    context.tr(
                      'Now bring the alcohol back to $restaurant.',
                      'Bring jetzt den Alkohol zurück zu $restaurant.',
                    ),
                    style: GText.subheading,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: GSpace.l),
          Row(
            children: [
              Icon(Icons.location_off_outlined, size: 22, color: p.secondary),
              const SizedBox(width: GSpace.m),
              Expanded(
                child: Text(
                  context.tr(
                    'The restaurant and the customer no longer see where you are.',
                    'Restaurant und Kundschaft sehen nicht mehr, wo du bist.',
                  ),
                  style: GText.small.copyWith(color: p.secondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
