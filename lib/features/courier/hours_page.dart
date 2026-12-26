import '../../core/beat.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/pricing.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import 'parts/courier_page.dart';
import 'parts/words.dart';

/// Today and the last seven days. Pay is by the hour, never by the delivery.
class HoursPage extends StatefulWidget {
  const HoursPage({super.key});

  @override
  State<HoursPage> createState() => _HoursPageState();
}

class _HoursPageState extends State<HoursPage> {
  bool _week = false;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final me = store.me;
    return CourierPage(
      title: context.tr('Hours and tips', 'Stunden und Trinkgeld'),
      children: [
        Padding(
          padding: GSpace.page,
          child: GSegmented<bool>(
            value: _week,
            onChanged: (value) => setState(() => _week = value),
            segments: [
              GSegment(false, context.tr('Today', 'Heute')),
              GSegment(true, context.tr('Last 7 days', 'Letzte 7 Tage')),
            ],
          ),
        ),
        const SizedBox(height: GSpace.xl),
        Beat(
          builder: (context, _) {
            final week = store.workWeek(me);
            return _Sums(days: _week ? week : [week.last], employer: store.employerOf(me));
          },
        ),
        if (_week) ..._weekPart(context, store, me) else ..._todayPart(context, me),
      ],
    );
  }

  List<Widget> _weekPart(BuildContext context, GryffStore store, Courier me) {
    final days = store.workWeek(me);
    return [
      SectionHeader(context.tr('Hours a day', 'Stunden pro Tag')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: MiniBars(
          height: 160,
          values: [for (final d in days) d.worked.inMinutes / 60],
          labels: [for (final d in days) dayName(context, d.day)],
          format: (v) => v == 0 ? '0' : v.toStringAsFixed(1),
          semanticLabel: context.tr('Hours a day', 'Stunden pro Tag'),
        ),
      ),
    ];
  }

  List<Widget> _todayPart(BuildContext context, Courier me) {
    final p = context.palette;
    final jobs = me.done.reversed.toList();
    return [
      SectionHeader(context.tr('Deliveries today', 'Lieferungen heute')),
      if (jobs.isEmpty)
        Padding(
          padding: GSpace.page,
          child: Text(
            context.tr(
              'None yet. They show up here after the drop-off.',
              'Noch keine. Nach der Übergabe stehen sie hier.',
            ),
            style: GText.body.copyWith(color: p.secondary),
          ),
        )
      else
        GRowGroup(
          children: [
            for (final job in jobs)
              GRow(
                title: job.restaurant,
                subtitle: '${clock(job.at)}, ${metersLabel(job.meters)}',
                trailing: job.tip == 0
                    ? null
                    : Text(
                        context.tr('${chf(job.tip)} tip', '${chf(job.tip)} Trinkgeld'),
                        style: GText.number,
                      ),
              ),
          ],
        ),
    ];
  }
}

/// Hours in large, then deliveries, tips and the wage behind the hours.
class _Sums extends StatelessWidget {
  const _Sums({required this.days, required this.employer});

  final List<DayWork> days;
  final String employer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final worked = days.fold(Duration.zero, (sum, d) => sum + d.worked);
    final jobs = days.fold(0, (sum, d) => sum + d.jobs);
    final tips = days.fold<double>(0, (sum, d) => sum + d.tips);
    final wage = days.fold<double>(0, (sum, d) => sum + d.wage);
    return Padding(
      padding: GSpace.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('On duty', 'Im Dienst'), style: GText.bodyStrong.copyWith(color: p.secondary)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(hoursLabel(context, worked), style: GText.bigNumber.copyWith(fontSize: 52)),
          ),
          const SizedBox(height: GSpace.side),
          Row(
            children: [
              Expanded(child: _Tile(context.tr('Deliveries', 'Lieferungen'), '$jobs')),
              const SizedBox(width: GSpace.m),
              Expanded(child: _Tile(context.tr('Tips', 'Trinkgeld'), chf(tips), color: GColors.gold)),
            ],
          ),
          const SizedBox(height: GSpace.m),
          GCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: GSpace.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.tr('Wage for these hours', 'Lohn für diese Stunden'),
                      style: GText.bodyStrong,
                    ),
                    StatusTag(context.tr('Sample figure', 'Beispielzahl')),
                  ],
                ),
                const SizedBox(height: GSpace.xs),
                Text(
                  chf(wage),
                  style: GText.title.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
                const SizedBox(height: GSpace.s),
                Text(
                  context.tr(
                    '${chf(Pricing.wagePerHour)} an hour, waiting included. $employer pays it, together with your tips.',
                    '${chf(Pricing.wagePerHour)} pro Stunde, auch fürs Warten. $employer zahlt ihn aus, zusammen mit dem Trinkgeld.',
                  ),
                  style: GText.small.copyWith(color: p.secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color == null ? context.palette.text : GColors.ink;
    // The same height in both tiles, also when a long amount gets smaller.
    Widget line(Widget text) => SizedBox(
      height: MediaQuery.textScalerOf(context).scale(29),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text),
    );
    return MergeSemantics(
      child: GCard(
        color: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(Text(label, style: GText.bodyStrong.copyWith(color: ink))),
            const SizedBox(height: GSpace.xs),
            line(
              Text(
                value,
                style: GText.title.copyWith(color: ink, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
