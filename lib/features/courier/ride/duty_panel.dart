import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/marks.dart';
import '../parts/road_layout.dart';

/// On duty and waiting, or off duty.
class DutyPanel extends StatelessWidget {
  const DutyPanel({super.key, required this.courier, required this.onDuty, this.notice});

  final Courier courier;
  final ValueChanged<bool> onDuty;

  /// Why the last offer or job went away.
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final employer = GryffScope.of(context).employerOf(courier);
    final on = courier.online;
    final seen = !on
        ? context.tr('Your position is not shared.', 'Deine Position wird nicht geteilt.')
        : courier.isPartner
        ? context.tr('Only $employer sees where you are.', 'Nur $employer sieht, wo du bist.')
        : context.tr(
            'Nobody sees where you are until you accept a delivery.',
            'Niemand sieht, wo du bist, bis du eine Lieferung annimmst.',
          );
    return StepPanel(
      action: GButton(
        on ? context.tr('Go off duty', 'Dienst beenden') : context.tr('Go on duty', 'Dienst beginnen'),
        size: GButtonSize.large,
        kind: on ? GButtonKind.soft : GButtonKind.primary,
        icon: on ? Icons.nightlight_round : null,
        onPressed: () => onDuty(!on),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EmployerMark(courier, size: 44),
              const SizedBox(width: GSpace.m),
              Expanded(
                child: Text(
                  on
                      ? context.tr('On duty for $employer', 'Im Dienst für $employer')
                      : context.tr('You work for $employer', 'Du arbeitest für $employer'),
                  style: GText.subheading,
                ),
              ),
            ],
          ),
          const SizedBox(height: GSpace.side),
          Semantics(
            liveRegion: true,
            child: FitWords(
              child: Text(
                on
                    ? context.tr('Waiting for a delivery', 'Warten auf eine Lieferung')
                    : context.tr('You are off duty', 'Du bist nicht im Dienst'),
                style: GText.display,
              ),
            ),
          ),
          const SizedBox(height: GSpace.s),
          if (notice != null) ...[
            Text(notice!, style: GText.body.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: GSpace.xs),
          ],
          Text(seen, style: GText.body.copyWith(color: p.secondary)),
        ],
      ),
    );
  }
}
