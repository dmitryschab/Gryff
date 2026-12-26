import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../restaurant_app.dart';
import '../widgets/pins.dart';
import '../words.dart';
import 'courier_form.dart';
import 'partner_sheet.dart';

/// The own team by name, the partner companies as companies, and a map with
/// the couriers who carry an order of this restaurant right now.
class CouriersScreen extends StatelessWidget {
  const CouriersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final id = store.operatorRestaurantId;
    final team = store.team(id);
    final lists = [
      SectionHeader(
        context.tr('Your team', 'Dein Team'),
        subtitle: context.tr('Employed by you, paid by the hour', 'Bei dir angestellt, im Stundenlohn'),
        action: context.tr('Add', 'Hinzufügen'),
        onAction: () => showCourierForm(context),
      ),
      if (team.isEmpty)
        _Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              context.tr(
                'Nobody here yet. Add your own couriers, or let a partner company deliver.',
                'Noch niemand da. Füge eigene Kuriere hinzu oder lass eine Partnerfirma liefern.',
              ),
              style: GText.body.secondary(context),
            ),
          ),
        )
      else
        _Card(child: GRowGroup(indent: 84, children: [for (final c in team) _TeamRow(c)])),
      SectionHeader(
        context.tr('Delivery partners', 'Lieferpartner'),
        subtitle: context.tr(
          'You book the company, it decides who drives',
          'Du buchst die Firma, sie entscheidet, wer fährt',
        ),
      ),
      _Card(child: GRowGroup(indent: 84, children: [for (final p in store.partners) _PartnerRow(p)])),
      const SizedBox(height: 24),
    ];
    final map = _RunningMap(store.restaurant(id));
    if (MediaQuery.sizeOf(context).width >= tabletWidth) {
      return Row(
        children: [
          Expanded(child: map),
          SizedBox(
            width: 440,
            child: ListView(padding: EdgeInsets.zero, children: lists),
          ),
        ],
      );
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(height: 256, child: map),
        ...lists,
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: GCard(padding: const EdgeInsets.symmetric(vertical: 4), child: child),
  );
}

class _TeamRow extends StatelessWidget {
  const _TeamRow(this.courier);

  final Courier courier;

  @override
  Widget build(BuildContext context) {
    final onJob = courier.orderId != null;
    return Row(
      children: [
        Expanded(
          child: GTap(
            onTap: () => showCourier(context, courier),
            builder: (context, pressed) => Container(
              color: pressed ? GColors.mist : null,
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  PersonBadge(courier.name, color: courier.color, vehicle: courier.vehicle.name),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(courier.name, style: GText.subheading),
                        Beat(
                          builder: (context, now) => Text(
                            doingNow(context, GryffScope.read(context), courier, now),
                            style: GText.small.secondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        GSwitch(
          value: courier.online,
          label: context.tr('${courier.name} on duty', '${courier.name} im Dienst'),
          // Nobody drops out in the middle of a delivery.
          onChanged: onJob ? null : (value) => GryffScope.read(context).setOnline(courier, value),
        ),
        const SizedBox(width: 16),
      ],
    );
  }
}

/// What somebody of the own team is doing, in words.
String doingNow(BuildContext context, GryffStore store, Courier c, DateTime now) {
  final job = store.jobOf(c);
  if (job == null) {
    return c.online
        ? context.tr('On duty, free', 'Im Dienst, frei')
        : context.tr('Off duty', 'Nicht im Dienst');
  }
  final n = job.number;
  final left = tight(minutesLabel(context, c.ride?.nominalLeft(now) ?? Duration.zero));
  final street = streetOf(job.place);
  return switch (job.courierState) {
    CourierState.offered => context.tr(
      'Has your request for order $n',
      'Hat deine Anfrage für Bestellung $n',
    ),
    CourierState.toRestaurant => context.tr(
      'Picks up order $n, here in $left',
      'Holt Bestellung $n, in $left hier',
    ),
    CourierState.atRestaurant => context.tr('Is here for order $n', 'Ist hier für Bestellung $n'),
    CourierState.toCustomer => context.tr(
      'Takes order $n to $street, $left',
      'Mit Bestellung $n unterwegs, $street, $left',
    ),
    _ => context.tr('Hands over order $n, $street', 'Übergibt Bestellung $n, $street'),
  };
}

class _PartnerRow extends StatelessWidget {
  const _PartnerRow(this.partner);

  final Partner partner;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final favourite = store.favouritePartners.contains(partner.id);
    return Row(
      children: [
        Expanded(
          child: GTap(
            onTap: () => showPartner(context, partner),
            builder: (context, pressed) => Container(
              color: pressed ? GColors.mist : null,
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  PersonBadge(partner.name, color: partner.color),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(partner.name, style: GText.subheading),
                        Text(partner.about.of(context), style: GText.small.secondary(context)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        GIconButton(
          favourite ? Icons.star_rounded : Icons.star_outline_rounded,
          color: favourite ? GColors.gold : GColors.slate,
          label: favourite
              ? context.tr('${partner.name} is a favourite', '${partner.name} ist ein Favorit')
              : context.tr('Make ${partner.name} a favourite', '${partner.name} als Favorit merken'),
          onPressed: () => GryffScope.read(context).toggleFavouritePartner(partner.id),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}

/// Only couriers with a running order of this restaurant are on this map.
class _RunningMap extends StatelessWidget {
  const _RunningMap(this.restaurant);

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final running = store
        .ordersOf(restaurant.id)
        .where((o) => o.active && o.courierState.index >= CourierState.toRestaurant.index)
        .toList();
    final riding = [for (final o in running) (o, store.rideOf(o))].where((x) => x.$2 != null).toList();
    final n = running.length;
    return Stack(
      children: [
        Positioned.fill(
          child: GryffMap(
            key: ValueKey([for (final o in running) '${o.id}${o.courierState.name}'].join()),
            center: restaurant.position,
            fit: riding.isEmpty
                ? null
                : [restaurant.position, for (final (_, ride) in riding) ...ride!.route.points],
            fitPadding: const EdgeInsets.fromLTRB(48, 84, 48, 36),
            interactive: MediaQuery.sizeOf(context).width >= tabletWidth,
            layers: [
              // The ways lie below the pins, the vehicles above them.
              for (final (o, ride) in riding)
                RideLayer(
                  key: ValueKey('way ${o.id}'),
                  ride: ride!,
                  vehicleAsset: store.courierOf(o)!.vehicle.asset,
                  vehicleSize: 0,
                ),
              PinLayer(
                pins: [
                  for (final (o, _) in riding)
                    if (o.courierState == CourierState.toCustomer) customerPin(o.place.position),
                  restaurantPin(restaurant),
                ],
              ),
              for (final (o, ride) in riding)
                RideLayer(
                  key: ValueKey(o.id),
                  ride: ride!,
                  vehicleAsset: store.courierOf(o)!.vehicle.asset,
                  vehicleSize: 48,
                  showPath: false,
                ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          top: 16,
          right: 16,
          child: Align(
            alignment: Alignment.centerLeft,
            child: MapPill(switch (n) {
              0 => context.tr('No delivery under way', 'Keine Lieferung unterwegs'),
              1 => context.tr('1 delivery under way', '1 Lieferung unterwegs'),
              _ => context.tr('$n deliveries under way', '$n Lieferungen unterwegs'),
            }),
          ),
        ),
      ],
    );
  }
}
