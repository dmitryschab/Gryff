import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/courier_page.dart';
import '../profile/profile_page.dart';
import 'choose_driver_sheet.dart';
import 'driver_map.dart';
import 'job_rows.dart';
import 'request_card.dart';

/// The screen of the person at the desk of a partner company: what restaurants
/// ask for, who is on the road and what the day looks like.
class DispatchDesk extends StatefulWidget {
  const DispatchDesk({super.key, required this.company});

  final Partner company;

  @override
  State<DispatchDesk> createState() => _DispatchDeskState();
}

class _DispatchDeskState extends State<DispatchDesk> {
  final _mapKey = GlobalKey();

  /// The driver the map looks at, `null` for everybody.
  String? _focus;

  void _look(String driverId) {
    setState(() => _focus = _focus == driverId ? null : driverId);
    // On a phone the map lies in the list, above the row.
    final map = _mapKey.currentContext;
    if (map != null && _focus != null) {
      Scrollable.ensureVisible(map, alignment: 0.05, duration: const Duration(milliseconds: 300));
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final map = DriverMap(
      company: widget.company,
      // In a list the finger scrolls.
      interactive: wide,
      focus: _focus,
      onFocus: (id) => setState(() => _focus = id),
    );
    return Scaffold(
      body: wide
          ? Row(
              children: [
                SizedBox(width: 440, child: SafeArea(right: false, child: _lists(context, null))),
                Expanded(child: map),
              ],
            )
          : SafeArea(bottom: false, child: _lists(context, map)),
    );
  }

  Widget _lists(BuildContext context, Widget? map) {
    final store = GryffScope.of(context);
    final company = widget.company;
    final requests = store.requestsFor(company.id);
    final jobs = store.jobsFor(company.id);
    final drivers = store.driversOf(company.id)..sort((a, b) => _rank(a).compareTo(_rank(b)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(company: company),
        Expanded(
          child: ListView(
            padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              SectionHeader(
                requests.length > 1
                    ? context.tr('${requests.length} open requests', '${requests.length} offene Anfragen')
                    : context.tr('Open request', 'Offene Anfrage'),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              ),
              if (requests.isEmpty)
                _Quiet(
                  context.tr(
                    'Nothing open. When a restaurant asks ${company.name}, it shows up here.',
                    'Nichts offen. Wenn ein Restaurant ${company.name} anfragt, steht es hier.',
                  ),
                ),
              for (final order in requests)
                Padding(
                  key: ValueKey(order.id),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: RequestCard(
                    order: order,
                    onAccept: () => showChooseDriver(context, order, company),
                    onDecline: () => store.declineRequest(order),
                  ),
                ),
              if (map != null)
                Padding(
                  key: _mapKey,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: SizedBox(
                    height: 300,
                    child: ClipRRect(borderRadius: GRadius.cardAll, child: map),
                  ),
                ),
              SectionHeader(context.tr('Deliveries under way', 'Laufende Lieferungen')),
              if (jobs.isEmpty) _Quiet(context.tr('Nobody is on a delivery.', 'Niemand ist unterwegs.')),
              GRowGroup(
                indent: 82,
                children: [
                  for (final order in jobs)
                    JobRow(
                      order: order,
                      driver: store.courierOf(order)!,
                      focused: _focus == order.courierId,
                      onTap: () => _look(order.courierId!),
                    ),
                ],
              ),
              SectionHeader(context.tr('Today', 'Heute')),
              _Totals(drivers: drivers, running: jobs.length),
              SectionHeader(context.tr('Team', 'Team')),
              GRowGroup(
                indent: 82,
                children: [
                  for (final d in drivers)
                    DriverRow(driver: d, focused: _focus == d.id, onTap: d.online ? () => _look(d.id) : null),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  static int _rank(Courier c) => c.free
      ? 0
      : c.online
      ? 1
      : 2;
}

class _Header extends StatelessWidget {
  const _Header({required this.company});

  final Partner company;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
      child: Row(
        children: [
          PersonBadge(company.name, color: company.color, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: FitWords(child: Text(company.name, style: GText.title)),
                ),
                Text(
                  context.tr('Dispatch desk', 'Disposition'),
                  style: GText.small.copyWith(color: context.palette.secondary),
                ),
              ],
            ),
          ),
          GIconButton(
            Icons.settings_outlined,
            label: context.tr('Settings', 'Einstellungen'),
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => _DeskSettings(company: company))),
          ),
        ],
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
    child: Text(text, style: GText.body.copyWith(color: context.palette.secondary)),
  );
}

/// Deliveries, turnover at the fixed prices, and who is on duty.
class _Totals extends StatelessWidget {
  const _Totals({required this.drivers, required this.running});

  final List<Courier> drivers;
  final int running;

  @override
  Widget build(BuildContext context) {
    final done = drivers.expand((d) => d.done);
    final turnover = done.fold<double>(0, (sum, job) => sum + Pricing.partnerPrice(job.meters));
    final onDuty = drivers.where((d) => d.online).length;
    final p = context.palette;
    Widget number(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: GText.title.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ),
        Text(label, style: GText.small.copyWith(color: p.secondary)),
      ],
    );
    return Padding(
      padding: GSpace.page,
      child: GCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            number(
              chf(turnover),
              context.tr('from restaurants, at fixed prices', 'von Restaurants, zu Fixpreisen'),
            ),
            const SizedBox(height: GSpace.l),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: number('${done.length}', context.tr('delivered', 'geliefert'))),
                Expanded(child: number('$running', context.tr('under way', 'unterwegs'))),
                Expanded(child: number('$onDuty', context.tr('on duty', 'im Dienst'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeskSettings extends StatelessWidget {
  const _DeskSettings({required this.company});

  final Partner company;

  @override
  Widget build(BuildContext context) {
    return CourierPage(
      title: company.name,
      children: [
        _Quiet(company.about.of(context)),
        SectionHeader(
          context.tr('Price list', 'Preisliste'),
          subtitle: context.tr(
            'Agreed with the restaurants in advance. Sample prices.',
            'Mit den Restaurants im Voraus vereinbart. Beispielpreise.',
          ),
        ),
        GRowGroup(
          children: [
            for (final (i, zone) in Pricing.partnerZones.indexed)
              GRow(
                title: i == Pricing.partnerZones.length - 1
                    ? context.tr('Longer trips', 'Längere Wege')
                    : context.tr('Up to ${zone.km} km', 'Bis ${zone.km} km'),
                trailing: Text(chf(zone.price), style: GText.number),
              ),
          ],
        ),
        SectionHeader(context.tr('Settings', 'Einstellungen')),
        const GRowGroup(indent: 58, children: [LanguageRow(), DemoRows()]),
      ],
    );
  }
}
