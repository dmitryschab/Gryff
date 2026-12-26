import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../basket/price_list.dart';
import '../common/labels.dart';
import '../common/sheets.dart';
import '../orders/order_lines.dart';
import 'live_stage.dart';
import 'order_story.dart';

/// Lies over the map and can be pulled up for the details.
class LivePanel extends StatelessWidget {
  const LivePanel(this.order, {super.key, required this.scroll});

  final Order order;
  final ScrollController scroll;

  Future<void> _cancel(BuildContext context) async {
    final store = GryffScope.read(context);
    final yes = await showGDialog(
      context,
      title: context.tr('Cancel this order?', 'Bestellung stornieren?'),
      message: context.tr(
        'The restaurant has not accepted yet, so it costs nothing.',
        'Das Restaurant hat noch nicht angenommen, darum kostet es nichts.',
      ),
      confirmLabel: context.tr('Cancel order', 'Stornieren'),
      cancelLabel: context.tr('Keep it', 'Behalten'),
      danger: true,
    );
    if (!yes || store.cancel(order) || !context.mounted) return;
    GToast.show(
      context,
      context.tr(
        'The restaurant was faster and is cooking already.',
        'Das Restaurant war schneller und kocht schon.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final onTheRoad =
        order.phase == OrderPhase.onTheWay || order.phase == OrderPhase.arrived;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: GColors.paper,
        borderRadius: GRadius.sheetTop,
        boxShadow: GShadow.float,
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            controller: scroll,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveStage(order),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: StageTrack(
                    stages: stagesOf(context, order),
                    current: stageIndex(order),
                  ),
                ),
                if (onTheRoad) _Courier(order),
                if (order.pickup) _WayThere(order),
                if (order.phase == OrderPhase.placed)
                  GRow(
                    icon: Icons.close_rounded,
                    title: context.tr('Cancel order', 'Bestellung stornieren'),
                    danger: true,
                    onTap: () => _cancel(context),
                  ),
                const Divider(indent: 20, endIndent: 20, height: 25),
                if (!order.pickup)
                  GRow(
                    icon: Icons.place_outlined,
                    title: streetOf(order.place),
                    subtitle: [
                      if (order.place.hint.isNotEmpty)
                        hintOf(context, order.place),
                      order.leaveAtDoor
                          ? context.tr(
                              'Leave it at the door',
                              'Vor die Tür stellen',
                            )
                          : context.tr('Hand it to me', 'Mir übergeben'),
                    ].join('\n'),
                  ),
                GRow(
                  icon: Icons.storefront_outlined,
                  title: r.name,
                  subtitle: context.tr(
                    'Questions about the food',
                    'Fragen zum Essen',
                  ),
                  onTap: () => askRestaurant(context, r),
                ),
                SectionHeader(
                  context.tr(
                    'Order ${order.number}',
                    'Bestellung ${order.number}',
                  ),
                ),
                Padding(
                  padding: GSpace.page,
                  child: Column(
                    children: [
                      OrderLines(order),
                      const SizedBox(height: GSpace.m),
                      PriceList(order),
                      SizedBox(
                        height: 24 + MediaQuery.paddingOf(context).bottom,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          IgnorePointer(
            child: Center(
              heightFactor: 1,
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  color: const Color(0x40000000),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// First name, vehicle and employer. No picture, no rating.
class _Courier extends StatelessWidget {
  const _Courier(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final c = store.courierOf(order);
    if (c == null) return const SizedBox.shrink();
    final from = store.employerOf(c);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
      child: Row(
        children: [
          PersonBadge(c.name, color: c.color, vehicle: c.vehicle.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name, style: GText.subheading),
                Text(
                  context.tr(
                    '${c.vehicle.label(context)}, from $from',
                    '${c.vehicle.label(context)}, von $from',
                  ),
                  style: GText.small.secondary(context),
                ),
              ],
            ),
          ),
          GIconButton(
            Icons.chat_bubble_outline_rounded,
            kind: GIconButtonKind.soft,
            label: context.tr('Write to ${c.name}', '${c.name} schreiben'),
            onPressed: () => showOutside(
              context,
              icon: Icons.chat_bubble_outline_rounded,
              title: context.tr('Write to ${c.name}', '${c.name} schreiben'),
              text: context.tr(
                'This is a demo, so nothing is sent. In the finished app a chat opens here. It closes when your food is delivered.',
                'Das ist eine Demo, darum wird nichts verschickt. In der fertigen App öffnet sich hier ein Chat. Er schliesst, wenn dein Essen da ist.',
              ),
            ),
          ),
          const SizedBox(width: 8),
          GIconButton(
            Icons.call_outlined,
            kind: GIconButtonKind.soft,
            label: context.tr('Call ${c.name}', '${c.name} anrufen'),
            onPressed: () => showOutside(
              context,
              icon: Icons.call_outlined,
              title: context.tr('Call ${c.name}', '${c.name} anrufen'),
              text: context.tr(
                'This is a demo, so nothing rings. In the finished app you talk to each other without seeing the other number.',
                'Das ist eine Demo, darum klingelt nichts. In der fertigen App sprecht ihr miteinander, ohne die Nummer des anderen zu sehen.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// For pickup orders: where to go.
class _WayThere extends StatelessWidget {
  const _WayThere(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        children: [
          GRow(
            icon: Icons.directions_walk_rounded,
            title: r.address,
            subtitle: context.tr(
              '${metersLabel(order.meters)} from you',
              '${metersLabel(order.meters)} von dir',
            ),
            padding: const EdgeInsets.symmetric(vertical: 10),
          ),
          const SizedBox(height: 4),
          GButton(
            context.tr('Open in your maps app', 'In deiner Karten-App öffnen'),
            kind: GButtonKind.soft,
            onPressed: () => showOutside(
              context,
              icon: Icons.map_outlined,
              title: context.tr('Directions to ${r.name}', 'Der Weg zu ${r.name}'),
              text: context.tr(
                'This is a demo, so you stay here. In the finished app your maps app opens with directions to ${r.address}.',
                'Das ist eine Demo, darum bleibst du hier. In der fertigen App öffnet sich deine Karten-App mit dem Weg zu ${r.address}.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
