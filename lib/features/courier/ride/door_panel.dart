import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/road_layout.dart';
import '../parts/words.dart';
import 'ride_panel.dart';

/// At the door. With alcohol the ID comes first, then the handover.
class DoorPanel extends StatefulWidget {
  const DoorPanel({
    super.key,
    required this.order,
    required this.onDelivered,
    required this.onProblem,
    required this.onCall,
  });

  final Order order;
  final VoidCallback onDelivered;
  final VoidCallback onProblem;
  final VoidCallback onCall;

  @override
  State<DoorPanel> createState() => _DoorPanelState();
}

class _DoorPanelState extends State<DoorPanel> {
  bool _oldEnough = false;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    if (order.minAge > 0 && !order.alcoholKept && !_oldEnough) {
      return _IdCheck(
        order: order,
        onOldEnough: () => setState(() => _oldEnough = true),
        onKeep: () => GryffScope.read(context).keepAlcohol(order),
      );
    }
    final p = context.palette;
    // Alcohol and cash need a person at the door.
    final inPerson = order.pay == PayWith.cash || (order.minAge > 0 && !order.alcoholKept);
    final leave = order.leaveAtDoor && !inPerson;
    final cash = order.total - order.refund;
    return StepPanel(
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TwoButtons(
            ProblemButton(onPressed: widget.onProblem),
            GButton(
              context.tr('Call', 'Anrufen'),
              icon: Icons.call_rounded,
              size: GButtonSize.large,
              kind: GButtonKind.soft,
              onPressed: widget.onCall,
            ),
          ),
          const SizedBox(height: GSpace.m),
          SwipeAction(
            label: context.tr('Swipe when delivered', 'Wischen, wenn geliefert'),
            onConfirmed: widget.onDelivered,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            leave
                ? context.tr('Leave it at the door', 'Vor die Tür stellen')
                : context.tr('Hand it over in person', 'Persönlich übergeben'),
            style: GText.subheading.copyWith(color: p.accent),
          ),
          const SizedBox(height: GSpace.xs),
          FitWords(child: Text(order.customer, style: GText.display)),
          const SizedBox(height: GSpace.s),
          Text(doorOf(order.place), style: GText.heading),
          if (order.place.hint.isNotEmpty)
            Text(
              hintOf(context, order.place),
              style: GText.subheading.copyWith(color: p.secondary, fontWeight: FontWeight.w500),
            ),
          if (order.courierNote.isNotEmpty) ...[
            const SizedBox(height: GSpace.m),
            NoteLine(order.courierNote),
          ],
          if (order.pay == PayWith.cash) ...[
            const SizedBox(height: GSpace.l),
            _Block(
              color: GColors.gold,
              ink: GColors.ink,
              icon: Icons.payments_rounded,
              title: chf(cash),
              text: context.tr('Collect this in cash', 'Diesen Betrag bar kassieren'),
            ),
          ],
          if (order.alcoholKept) ...[
            const SizedBox(height: GSpace.l),
            _Block(
              color: p.fill,
              ink: p.text,
              icon: Icons.keyboard_return_rounded,
              title: context.tr('Keep the alcohol', 'Alkohol behalten'),
              text: context.tr(
                'Bring it back to the restaurant. ${order.customer} gets ${chf(order.refund)} back. Everything else you hand over as usual.',
                'Bring ihn ins Restaurant zurück. ${order.customer} bekommt ${chf(order.refund)} zurück. Alles andere übergibst du wie sonst.',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A person with an ID in front of you. Nothing goes on without an answer.
class _IdCheck extends StatelessWidget {
  const _IdCheck({required this.order, required this.onOldEnough, required this.onKeep});

  final Order order;
  final VoidCallback onOldEnough;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = GryffScope.read(context).now();
    final born = dateLabel(DateTime(today.year - order.minAge, today.month, today.day));
    final drinks = order.lines.where((l) => l.dish.alcohol > 0);
    return StepPanel(
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GButton(context.tr('Old enough', 'Alt genug'), size: GButtonSize.large, onPressed: onOldEnough),
          const SizedBox(height: GSpace.m),
          GButton(
            context.tr('No ID or too young', 'Kein Ausweis oder zu jung'),
            size: GButtonSize.large,
            kind: GButtonKind.outline,
            onPressed: onKeep,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'ID of ${order.customer}, date of birth:',
              'Ausweis von ${order.customer}, Geburtsdatum:',
            ),
            style: GText.subheading.copyWith(color: p.accent),
          ),
          const SizedBox(height: GSpace.s),
          FitWords(child: Text(context.tr('$born or earlier?', '$born oder früher?'), style: GText.display)),
          const SizedBox(height: GSpace.m),
          Text(
            context.tr(
              'Minimum age ${order.minAge}. Passport, ID card, residence permit or driving licence. Compare the photo.',
              'Mindestalter ${order.minAge}. Pass, Identitätskarte, Ausländerausweis oder Führerausweis. Foto vergleichen.',
            ),
            style: GText.body.copyWith(color: p.secondary),
          ),
          const SizedBox(height: GSpace.l),
          for (final line in drinks)
            Padding(
              padding: const EdgeInsets.only(bottom: GSpace.xs),
              child: Text('${line.quantity}x ${line.dish.name.of(context)}', style: GText.subheading),
            ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.color,
    required this.ink,
    required this.icon,
    required this.title,
    required this.text,
  });

  final Color color;
  final Color ink;
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(GSpace.l),
    decoration: BoxDecoration(color: color, borderRadius: GRadius.cardAll),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 30, color: ink),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: GText.title.copyWith(color: ink)),
              const SizedBox(height: GSpace.xs),
              Text(text, style: GText.body.copyWith(color: ink, height: 1.35)),
            ],
          ),
        ),
      ],
    ),
  );
}
