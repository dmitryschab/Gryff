import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/marks.dart';
import '../parts/road_layout.dart';
import 'ride_panel.dart';

/// At the counter: the number to say out loud, what goes into the bag, and
/// how long the kitchen still needs.
class PickupPanel extends StatefulWidget {
  const PickupPanel({super.key, required this.order, required this.onPickedUp, required this.onProblem});

  final Order order;
  final VoidCallback onPickedUp;
  final VoidCallback onProblem;

  @override
  State<PickupPanel> createState() => _PickupPanelState();
}

class _PickupPanelState extends State<PickupPanel> {
  final Set<int> _inBag = {};

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final restaurant = GryffScope.of(context).restaurant(order.restaurantId);
    final ready = order.kitchen == KitchenState.ready;
    return StepPanel(
      padding: const EdgeInsets.only(top: GSpace.s),
      header: Container(
        color: restaurant.color,
        height: 156,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(right: -56, top: -22, child: PlateImage(restaurant.heroPlates.firstOrNull, size: 200)),
            Positioned(
              left: 20,
              top: 16,
              right: 150,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Order number', 'Bestellnummer'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GText.bodyStrong.onPlate,
                  ),
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      child: Text(order.number, style: RoadText.huge.onPlate),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KitchenLine(order),
          const SizedBox(height: 14),
          TwoButtons(
            split: const (2, 3),
            ProblemButton(onPressed: widget.onProblem),
            GButton(
              context.tr('Picked up', 'Abgeholt'),
              size: GButtonSize.large,
              onPressed: ready ? widget.onPickedUp : null,
            ),
          ),
        ],
      ),
      child: GRowGroup(
        indent: 62,
        children: [
          for (final (i, line) in order.lines.indexed)
            _BagRow(
              line: line,
              inBag: _inBag.contains(i),
              onTap: () => setState(() => _inBag.contains(i) ? _inBag.remove(i) : _inBag.add(i)),
            ),
        ],
      ),
    );
  }
}

/// "The kitchen needs about 4 min", with a bar that fills.
class KitchenLine extends StatelessWidget {
  const KitchenLine(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (order.kitchen != KitchenState.cooking) {
      return Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, size: 28, color: p.good),
            const SizedBox(width: GSpace.m),
            Expanded(
              child: Text(context.tr('The food is ready', 'Das Essen ist fertig'), style: GText.heading),
            ),
          ],
        ),
      );
    }
    return Beat(
      builder: (context, now) {
        final left = minutesLabel(context, order.cookLeftAt(now));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr('Ready in about $left', 'Fertig in etwa $left'), style: GText.heading),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(GRadius.round),
              child: LinearProgressIndicator(
                value: order.cookedAt(now),
                minHeight: 8,
                color: GColors.gold,
                backgroundColor: p.fill,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One dish to tick off, 64 px high.
class _BagRow extends StatelessWidget {
  const _BagRow({required this.line, required this.inBag, required this.onTap});

  final Line line;
  final bool inBag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final extra = [
      ...line.picks.map((c) => c.name.of(context)),
      if (line.note.isNotEmpty) line.note,
    ].join(', ');
    final faded = inBag ? p.secondary : p.text;
    return GTap(
      onTap: onTap,
      checked: inBag,
      button: false,
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 64),
        color: pressed ? p.text.withValues(alpha: 0.05) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            Icon(
              inBag ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 30,
              color: inBag ? p.good : p.secondary,
            ),
            const SizedBox(width: GSpace.m),
            Text('${line.quantity}x', style: GText.heading.copyWith(color: faded)),
            const SizedBox(width: GSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(line.dish.name.of(context), style: GText.subheading.copyWith(color: faded)),
                  if (extra.isNotEmpty) Text(extra, style: GText.small.copyWith(color: p.secondary)),
                ],
              ),
            ),
            if (line.dish.alcohol > 0) ...[
              const SizedBox(width: GSpace.s),
              StatusTag(
                context.tr('from ${line.dish.alcohol}', 'ab ${line.dish.alcohol}'),
                icon: Icons.badge_outlined,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
