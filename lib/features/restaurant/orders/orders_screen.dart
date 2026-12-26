import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../restaurant_app.dart';
import '../restaurant_header.dart';
import '../widgets/note_box.dart';
import '../words.dart';
import 'done_orders.dart';
import 'new_order_card.dart';
import 'order_card.dart';

/// All orders of the day by stage: one list on a phone, columns on a tablet.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _sections = {for (final s in Stage.values) s: GlobalKey()};

  void _jump(Stage stage) {
    final target = _sections[stage]!.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final id = store.operatorRestaurantId;
    final by = {for (final s in Stage.values) s: <Order>[]};
    for (final o in store.ordersOf(id)) {
      by[Stage.of(o)]!.add(o);
    }
    final closed = store.isOpen(id) ? null : const _ClosedNote();
    if (MediaQuery.sizeOf(context).width >= tabletWidth) return _columns(by, closed);
    final quiet = Stage.values.every((s) => s == Stage.done || by[s]!.isEmpty);
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(
          child: ColoredBox(
            color: GColors.paper,
            child: Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 10), child: ServiceControls()),
          ),
        ),
        PinnedHeaderSliver(
          child: _StageTiles(
            counts: {for (final s in Stage.values) s: by[s]!.length},
            color: store.restaurant(id).color,
            onTap: _jump,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?closed,
                if (quiet) const _Quiet(),
                for (final s in Stage.values)
                  if (by[s]!.isNotEmpty) _Section(key: _sections[s], stage: s, orders: by[s]!),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _columns(Map<Stage, List<Order>> by, Widget? closed) {
    Widget column(List<Stage> stages) => Expanded(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
        children: [
          if (stages.contains(Stage.fresh)) ?closed,
          for (final s in stages) _Section(stage: s, orders: by[s]!, showEmpty: true),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: box.maxWidth >= 1240
              ? [
                  column([Stage.fresh]),
                  column([Stage.kitchen]),
                  column([Stage.ready]),
                  column([Stage.onTheWay, Stage.done]),
                ]
              : box.maxWidth < 860
              ? [
                  column([Stage.fresh, Stage.kitchen]),
                  column([Stage.ready, Stage.onTheWay, Stage.done]),
                ]
              : [
                  column([Stage.fresh]),
                  column([Stage.kitchen]),
                  column([Stage.ready, Stage.onTheWay, Stage.done]),
                ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.stage, required this.orders, this.showEmpty = false});

  final Stage stage;
  final List<Order> orders;
  final bool showEmpty;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
          child: Semantics(
            header: true,
            child: Row(
              children: [
                Flexible(child: Text(stage.title(context), style: GText.heading)),
                const SizedBox(width: 8),
                Text('${orders.length}', style: GText.heading.secondary(context)),
              ],
            ),
          ),
        ),
        if (orders.isEmpty && showEmpty) _EmptyLine(stage),
        if (stage == Stage.done && orders.isNotEmpty)
          DoneOrders(orders)
        else
          for (final o in orders)
            Padding(
              key: ValueKey(o.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: stage == Stage.fresh ? NewOrderCard(o) : OrderCard(o),
            ),
      ],
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.stage);

  final Stage stage;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: GRadius.cardAll,
      border: Border.all(color: GColors.line, width: 1.5),
    ),
    child: Text(switch (stage) {
      Stage.fresh => context.tr(
        'New orders appear here right away.',
        'Neue Bestellungen erscheinen sofort hier.',
      ),
      Stage.kitchen => context.tr('Nothing on the stove.', 'Nichts auf dem Herd.'),
      Stage.ready => context.tr('Nothing waits for pickup.', 'Nichts wartet auf die Abholung.'),
      Stage.onTheWay => context.tr('No order is on the way.', 'Keine Bestellung ist unterwegs.'),
      Stage.done => context.tr('Finished orders collect here.', 'Erledigte Bestellungen sammeln sich hier.'),
    }, style: GText.body.secondary(context)),
  );
}

/// Counts of all stages, always in sight. A tap scrolls to the stage.
class _StageTiles extends StatelessWidget {
  const _StageTiles({required this.counts, required this.color, required this.onTap});

  final Map<Stage, int> counts;
  final Color color;
  final ValueChanged<Stage> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      // Large text makes all tiles smaller together, so that they stay equal.
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [for (final s in Stage.values) _tile(context, p, s)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, GPalette p, Stage s) {
    final n = counts[s]!;
    final ink = n == 0 ? p.secondary : p.text;
    final loud = s == Stage.fresh && n > 0;
    return GTap(
      onTap: n == 0 ? null : () => onTap(s),
      label: '${s.title(context)}, $n',
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minWidth: 62),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        decoration: BoxDecoration(
          color: pressedShade(loud ? color : p.surface, pressed),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Column(
          children: [
            Text('$n', style: GText.title.tint(ink)),
            const SizedBox(height: 1),
            Text(s.short(context), maxLines: 1, style: GText.label.tint(ink)),
          ],
        ),
      ),
    );
  }
}

class _ClosedNote extends StatelessWidget {
  const _ClosedNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: NoteBox(
      context.tr(
        'You are closed. Customers see your menu but cannot order. Open orders go on as usual.',
        'Du hast geschlossen. Gäste sehen deine Speisekarte, können aber nicht bestellen. Offene Bestellungen laufen normal weiter.',
      ),
      icon: Icons.door_front_door_outlined,
      tone: GTone.bad,
    ),
  );
}

class _Quiet extends StatelessWidget {
  const _Quiet();

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.notifications_none_rounded,
    message: context.tr(
      'All quiet. New orders appear here right away.',
      'Alles ruhig. Neue Bestellungen erscheinen sofort hier.',
    ),
  );
}
