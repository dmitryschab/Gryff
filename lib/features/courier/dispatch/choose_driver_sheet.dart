import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../profile/profile_page.dart';
import 'job_rows.dart';

/// The company accepts and decides who goes. The driver then confirms.
Future<void> showChooseDriver(BuildContext context, Order order, Partner company) async {
  final picked = ValueNotifier<String?>(null);
  final restaurant = GryffScope.read(context).restaurant(order.restaurantId).name;
  await showGSheet<void>(
    context,
    title: context.tr('Who goes to $restaurant?', 'Wer fährt zu $restaurant?'),
    padding: const EdgeInsets.only(bottom: 8),
    builder: (context) => _Drivers(order: order, company: company, picked: picked),
    footer: (context) => ValueListenableBuilder(
      valueListenable: picked,
      builder: (context, id, _) {
        final store = GryffScope.of(context);
        final driver = store.courier(id);
        if (_ranOut(context, order, company) || _nobody(context, order, company)) {
          return GButton(
            context.tr('Close', 'Schliessen'),
            kind: GButtonKind.soft,
            onPressed: () => Navigator.of(context).pop(),
          );
        }
        return GButton(
          driver == null
              ? context.tr('Choose a driver', 'Wähle, wer fährt')
              : context.tr('Send ${driver.name}', '${driver.name} schicken'),
          onPressed: driver == null
              ? null
              : () {
                  if (store.dispatch(order, driver)) Navigator.of(context).pop();
                },
        );
      },
    ),
  );
  picked.dispose();
}

/// The question can run out while the sheet is open. A sheet that is closing keeps its looks.
bool _ranOut(BuildContext context, Order order, Partner company) =>
    ModalRoute.of(context)!.isCurrent &&
    (order.partnerId != company.id || order.courierId != null || order.courierState != CourierState.offered);

/// Nobody can go, so there is nothing to choose.
bool _nobody(BuildContext context, Order order, Partner company) =>
    ModalRoute.of(context)!.isCurrent &&
    GryffScope.of(context).driversFor(order, company.id).every((option) => option.hurdle != null);

class _Drivers extends StatelessWidget {
  const _Drivers({required this.order, required this.company, required this.picked});

  final Order order;
  final Partner company;
  final ValueNotifier<String?> picked;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    if (_ranOut(context, order, company)) {
      return Padding(
        padding: GSpace.page,
        child: Text(
          context.tr(
            'The time for this request ran out. The restaurant asks somebody else.',
            'Die Zeit für diese Anfrage ist abgelaufen. Das Restaurant fragt jemand anderen.',
          ),
          style: GText.subheading,
        ),
      );
    }
    return ValueListenableBuilder(
      valueListenable: picked,
      builder: (context, id, _) => Beat(
        builder: (context, now) => GRowGroup(
          children: [
            for (final option in store.driversFor(order, company.id))
              _Option(
                option: option,
                now: now,
                selected: option.id == id,
                onTap: option.hurdle == null ? () => picked.value = option.id : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.option, required this.now, required this.selected, required this.onTap});

  final DispatchOption option;
  final DateTime now;
  final bool selected;
  final VoidCallback? onTap;

  String _why(BuildContext context, Hurdle hurdle) => switch (hurdle) {
    Hurdle.offDuty => context.tr('Off duty', 'Nicht im Dienst'),
    Hurdle.busy => context.tr('On another delivery', 'Mit einer anderen Lieferung unterwegs'),
    Hurdle.declined => context.tr('Not available for this one', 'Für diese nicht verfügbar'),
    Hurdle.carFreeZone => context.tr(
      'Cars may not enter the inner city now, a bike can',
      'Autos dürfen jetzt nicht in die Innenstadt, Velos schon',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final driver = option.courier!;
    final hurdle = option.hurdle;
    return GTap(
      onTap: onTap,
      checked: selected,
      inGroup: true,
      button: false,
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 76),
        color: selected
            ? p.accentSoft
            : pressed
            ? p.text.withValues(alpha: 0.05)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Opacity(
          opacity: hurdle == null ? 1 : 0.75,
          child: Row(
            children: [
              PersonBadge(driver.name, color: driver.color, vehicle: driver.vehicle.name),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(driver.name, style: GText.subheading),
                    Text(
                      hurdle == null ? workedLine(context, driver, now) : _why(context, hurdle),
                      style: GText.small.copyWith(color: p.secondary),
                    ),
                    if (hurdle == null && driver.vehicle.isCar) ...[
                      const SizedBox(height: 6),
                      DriveLimitBar(driver.workedAt(now)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: GSpace.l),
              if (hurdle == null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(minutesLabel(context, option.eta), style: GText.heading),
                    Text(
                      context.tr('to get there', 'bis dort'),
                      style: GText.small.copyWith(color: p.secondary),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
