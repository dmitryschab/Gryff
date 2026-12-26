import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/geo/basel_geo.dart';
import '../../../core/geo/ride.dart';
import '../../../ui/kit.dart';
import '../parts/marks.dart';
import '../parts/road_layout.dart';

/// On the way: time and metres left, where to, and "I am here".
class RidePanel extends StatelessWidget {
  const RidePanel({
    super.key,
    required this.ride,
    required this.target,
    required this.address,
    required this.onHere,
    required this.onProblem,
    this.note = '',
  });

  /// Empty for the short moment between arriving and the next step.
  final Ride? ride;
  final String target;
  final String address;
  final String note;
  final VoidCallback onHere;
  final VoidCallback onProblem;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return StepPanel(
      action: TwoButtons(
        split: const (2, 3),
        ProblemButton(onPressed: onProblem),
        GButton(context.tr('I am here', 'Ich bin da'), size: GButtonSize.large, onPressed: onHere),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Beat(
            builder: (context, now) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(minutesLabel(context, ride?.nominalLeft(now) ?? Duration.zero), style: RoadText.large),
                  const SizedBox(width: GSpace.l),
                  Text(
                    metersLabel(ride?.metersLeft(now) ?? 0),
                    style: GText.title.copyWith(
                      color: p.secondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: GSpace.m),
          FitWords(child: Text(target, style: GText.title)),
          const SizedBox(height: 2),
          Text(
            address,
            style: GText.subheading.copyWith(color: p.secondary, fontWeight: FontWeight.w500),
          ),
          if (note.isNotEmpty) ...[const SizedBox(height: GSpace.m), NoteLine(note)],
        ],
      ),
    );
  }
}

/// Same size and place in every step.
class ProblemButton extends StatelessWidget {
  const ProblemButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => GButton(
    context.tr('Problem?', 'Problem?'),
    size: GButtonSize.large,
    kind: GButtonKind.soft,
    onPressed: onPressed,
  );
}

/// What the customer wrote for the courier.
class NoteLine extends StatelessWidget {
  const NoteLine(this.note, {super.key});

  final String note;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.chat_bubble_rounded, size: 22, color: p.accent),
        const SizedBox(width: GSpace.m),
        Expanded(child: Text(note, style: GText.subheading)),
      ],
    );
  }
}

/// The next turn in letters you can read from a handlebar.
class TurnBanner extends StatelessWidget {
  const TurnBanner({super.key, required this.ride, required this.target});

  final Ride ride;

  /// Name of the place at the end of the route.
  final String target;

  static IconData _icon(double turn) {
    final right = turn > 0;
    return switch (turn.abs()) {
      < 22 => Icons.straight_rounded,
      < 55 => right ? Icons.turn_slight_right_rounded : Icons.turn_slight_left_rounded,
      < 125 => right ? Icons.turn_right_rounded : Icons.turn_left_rounded,
      < 165 => right ? Icons.turn_sharp_right_rounded : Icons.turn_sharp_left_rounded,
      _ => right ? Icons.u_turn_right_rounded : Icons.u_turn_left_rounded,
    };
  }

  /// The next change worth saying, and how far it is. A bridge without a name
  /// that goes straight on is none.
  (RouteStep?, double) _next(DateTime now) {
    final steps = ride.route.steps;
    var meters = ride.metersToNextStep(now);
    final at = ride.nextStepAt(now);
    if (at == null) return (null, meters);
    for (final step in steps.skip(steps.indexOf(at))) {
      if (step.street.isNotEmpty || step.turn.abs() >= 22) return (step, meters);
      meters += step.meters;
    }
    return (null, meters);
  }

  String _say(BuildContext context, RouteStep? step) {
    if (step == null) return target;
    if (step.street.isNotEmpty) return step.street;
    return step.turn > 0
        ? context.tr('Turn right', 'Rechts abbiegen')
        : context.tr('Turn left', 'Links abbiegen');
  }

  @override
  Widget build(BuildContext context) {
    return Beat(
      builder: (context, now) {
        final (next, meters) = _next(now);
        return Semantics(
          container: true,
          child: MapCard(
            color: GColors.cobalt,
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            child: Row(
              children: [
                Icon(next == null ? Icons.place_rounded : _icon(next.turn), size: 60, color: GColors.paper),
                const SizedBox(width: GSpace.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(metersLabel(meters), style: GText.display.onInk),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_say(context, next), style: GText.heading.onInk),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The small sign that is there as long as the position is shared.
class SharedSign extends StatelessWidget {
  const SharedSign({super.key});

  @override
  Widget build(BuildContext context) =>
      MapPill(context.tr('Position shared', 'Position geteilt'), icon: Icons.share_location_rounded);
}
