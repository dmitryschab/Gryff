import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../orders/order_papers.dart';
import '../restaurant_app.dart';
import '../widgets/note_box.dart';

/// Today and the last seven days on one page.
class NumbersScreen extends StatelessWidget {
  const NumbersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final id = store.operatorRestaurantId;
    final done = store.ordersOf(id).where((o) => o.deliveredAt != null).toList();
    final week = store.week(id);
    final today = [_Today(done, color: store.restaurant(id).color), _WhoDelivered(done)];
    final past = [_Week(week), _Shares(week)];
    final note = NoteBox(
      context.tr(
        'This is a demo. The six days before today are made-up samples. “Today” counts your orders in this demo, five of them were there from the start.',
        'Das ist eine Demo. Die sechs Tage vor heute sind erfundene Beispiele. «Heute» zählt deine Bestellungen in dieser Demo, fünf davon waren von Anfang an da.',
      ),
      tone: GTone.strong,
    );
    Widget column(List<Widget> cards) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: c)],
    );
    final wide = MediaQuery.sizeOf(context).width >= tabletWidth;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: wide
          ? [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(child: column([...today, note])),
                  Expanded(child: column(past)),
                ],
              ),
            ]
          : [
              column([...today, ...past, note]),
            ],
    );
  }
}

class _Today extends StatelessWidget {
  const _Today(this.done, {required this.color});

  final List<Order> done;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sales = done.fold<double>(0, (sum, o) => sum + o.subtotal - o.refund);
    final n = done.length;
    final prep = n == 0 ? null : done.fold<int>(0, (sum, o) => sum + o.prepMinutes) / n;
    return GCard(
      color: color,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('Sales today', 'Umsatz heute'), style: GText.bodyStrong.onPlate),
          const SizedBox(height: 2),
          Price.big(sales, color: GColors.ink),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              _Figure('$n', context.tr('orders', 'Bestellungen')),
              _Figure(
                n == 0 ? '–' : chf(sales / n).substring(4),
                context.tr('CHF per order', 'CHF pro Bestellung'),
              ),
              _Figure(
                prep == null ? '–' : '${prep.round()}',
                context.tr('min to prepare', 'Min. Zubereitung'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: GText.title.onPlate),
          ),
          FitWords(child: Text(label, style: GText.small.onPlate)),
        ],
      ),
    ),
  );
}

class _WhoDelivered extends StatelessWidget {
  const _WhoDelivered(this.done);

  final List<Order> done;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final rides = done.where((o) => !o.pickup).toList();
    final byPartner = rides.where((o) => o.partnerId != null).toList();
    final own = rides.length - byPartner.length;
    double cost(Iterable<Order> list) => list.fold(0, (sum, o) => sum + partnerPriceOf(o));
    return GCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Who delivered today', 'Wer heute geliefert hat'), style: GText.heading),
          const SizedBox(height: 14),
          if (rides.isEmpty)
            Text(
              context.tr('No finished delivery yet.', 'Noch keine Lieferung abgeschlossen.'),
              style: GText.body.secondary(context),
            )
          else ...[
            _SplitBar(own: own, partners: byPartner.length),
            const SizedBox(height: 14),
            _Line(
              GColors.cobalt,
              context.tr('Your team', 'Dein Team'),
              _deliveries(context, own),
              context.tr('No extra cost', 'Ohne Mehrkosten'),
            ),
            for (final p in store.partners)
              if (byPartner.any((o) => o.partnerId == p.id)) ...[
                const SizedBox(height: 10),
                _Line(
                  GColors.cobaltPale,
                  p.name,
                  _deliveries(context, byPartner.where((o) => o.partnerId == p.id).length),
                  chf(cost(byPartner.where((o) => o.partnerId == p.id))),
                ),
              ],
            const Divider(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Partners cost today', 'Partner kosten heute'),
                    style: GText.bodyStrong,
                  ),
                ),
                const SizedBox(width: 12),
                Text(chf(cost(byPartner)), style: GText.subheading),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

String _deliveries(BuildContext context, int n) =>
    n == 1 ? context.tr('1 delivery', '1 Lieferung') : context.tr('$n deliveries', '$n Lieferungen');

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.own, required this.partners});

  final int own;
  final int partners;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      spacing: 3,
      children: [
        for (final (n, color) in [(own, GColors.cobalt), (partners, GColors.cobaltPale)])
          if (n > 0)
            Expanded(
              flex: n,
              child: Container(
                height: 20,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
              ),
            ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.color, this.name, this.count, this.cost);

  final Color color;
  final String name;
  final String count;
  final String cost;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitWords(child: Text(name, style: GText.bodyStrong)),
              FitWords(child: Text(count, style: GText.small.secondary(context))),
            ],
          ),
        ),
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Text(cost, textAlign: TextAlign.end, style: GText.number),
        ),
      ],
    ),
  );
}

class _Week extends StatefulWidget {
  const _Week(this.week);

  final List<DaySales> week;

  @override
  State<_Week> createState() => _WeekState();
}

class _WeekState extends State<_Week> {
  bool _sales = true;

  @override
  Widget build(BuildContext context) {
    final week = widget.week;
    final sum = week.fold<double>(0, (sum, d) => sum + (_sales ? d.sales : d.orders));
    return GCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.tr('Last seven days', 'Letzte sieben Tage'), style: GText.heading),
              ),
              const SizedBox(width: 8),
              StatusTag(context.tr('Sample', 'Beispiel')),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _sales
                ? context.tr('${chf(sum)} in total', '${chf(sum)} insgesamt')
                : context.tr('${sum.round()} orders in total', '${sum.round()} Bestellungen insgesamt'),
            style: GText.body.secondary(context),
          ),
          const SizedBox(height: 14),
          GSegmented<bool>(
            value: _sales,
            onChanged: (value) => setState(() => _sales = value),
            segments: [
              GSegment(true, context.tr('Sales in CHF', 'Umsatz in CHF')),
              GSegment(false, context.tr('Orders', 'Bestellungen')),
            ],
          ),
          const SizedBox(height: 18),
          MiniBars(
            values: [for (final d in week) _sales ? d.sales : d.orders],
            labels: [for (final d in week) _weekday(context, d.day)],
            semanticLabel: _sales ? context.tr('Sales', 'Umsatz') : context.tr('Orders', 'Bestellungen'),
          ),
        ],
      ),
    );
  }

  static String _weekday(BuildContext context, DateTime day) => context.tr(
    const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day.weekday - 1],
    const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'][day.weekday - 1],
  );
}

class _Shares extends StatelessWidget {
  const _Shares(this.week);

  final List<DaySales> week;

  @override
  Widget build(BuildContext context) {
    final all = week.fold<int>(0, (sum, d) => sum + d.orders);
    final partners = week.fold<int>(0, (sum, d) => sum + d.byPartners);
    return GCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Your team and partners', 'Dein Team und Partner'),
                  style: GText.heading,
                ),
              ),
              const SizedBox(width: 8),
              StatusTag(context.tr('Sample', 'Beispiel')),
            ],
          ),
          const SizedBox(height: 14),
          _SplitBar(own: all - partners, partners: partners),
          const SizedBox(height: 14),
          _Line(
            GColors.cobalt,
            context.tr('Your team', 'Dein Team'),
            _deliveries(context, all - partners),
            _share(all - partners, all),
          ),
          const SizedBox(height: 10),
          _Line(
            GColors.cobaltPale,
            context.tr('Partners', 'Partner'),
            _deliveries(context, partners),
            _share(partners, all),
          ),
        ],
      ),
    );
  }

  static String _share(int n, int all) => all == 0 ? '0 %' : '${(n / all * 100).round()} %';
}
