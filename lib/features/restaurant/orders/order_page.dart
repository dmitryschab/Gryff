import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../dispatch/way_map.dart';
import '../restaurant_app.dart';
import '../widgets/note_box.dart';
import '../widgets/outside_sheet.dart';
import '../widgets/page_frame.dart';
import '../words.dart';
import 'courier_line.dart';
import 'order_actions.dart';
import 'order_blocks.dart';
import 'order_papers.dart';
import 'order_timeline.dart';

Future<void> openOrder(BuildContext context, Order order) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderPage(order)));

/// Everything about one order.
class OrderPage extends StatelessWidget {
  const OrderPage(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    // The page stays in place while the order changes below it.
    GryffScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= tabletWidth;
    final safe = MediaQuery.paddingOf(context);
    final details = [
      _State(order),
      if (!order.pickup && order.end == OrderEnd.open) _Delivery(order),
      OrderDishes(order),
      OrderCustomer(order),
      OrderTimeline(order),
      if (order.end == OrderEnd.open) OrderPapers(order),
    ];
    final footer = OrderActions.any(order)
        ? Container(
            decoration: const BoxDecoration(
              color: GColors.paper,
              border: Border(top: BorderSide(color: GColors.line)),
            ),
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + safe.bottom),
            child: OrderActions(order),
          )
        : null;
    final back = Positioned(
      left: 12,
      top: 12 + safe.top,
      child: const BackAction(kind: GIconButtonKind.floating),
    );
    if (wide) {
      return Scaffold(
        backgroundColor: GColors.mist,
        body: Row(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _Hero(order)),
                  back,
                ],
              ),
            ),
            SizedBox(
              width: 460,
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.only(top: 12 + safe.top, bottom: 24),
                      children: details,
                    ),
                  ),
                  ?footer,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: GColors.mist,
      body: Column(
        children: [
          // The map stays in sight while the details scroll.
          SizedBox(
            height: safe.top + (MediaQuery.sizeOf(context).height * 0.29).clamp(180, 300),
            child: Stack(
              children: [
                Positioned.fill(child: _Hero(order)),
                back,
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(bottom: footer == null ? 24 + safe.bottom : 24),
              children: details,
            ),
          ),
          ?footer,
        ],
      ),
    );
  }
}

/// The map of the delivery, or the plates when nobody rides.
class _Hero extends StatelessWidget {
  const _Hero(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    if (order.pickup || order.end != OrderEnd.open) {
      final plates = order.lines.map((l) => l.dish.image).nonNulls.toList();
      return LayoutBuilder(
        builder: (context, box) => PlateStage(
          color: GryffScope.read(context).restaurant(order.restaurantId).color,
          plates: plates,
          layout: PlateLayout.hero,
          height: box.maxHeight,
          radius: BorderRadius.zero,
        ),
      );
    }
    return WayMap(
      order,
      live: true,
      interactive: true,
      fitPadding: EdgeInsets.fromLTRB(48, 56 + MediaQuery.paddingOf(context).top, 48, 44),
    );
  }
}

/// The one sentence that says how things stand.
class _State extends StatelessWidget {
  const _State(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
    child: Beat(
      builder: (context, now) {
        final store = GryffScope.read(context);
        final late = lateBy(store, order, now);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${orderTitle(context, order)}, ${shortName(order.customer)}',
              style: GText.body.secondary(context),
            ),
            const SizedBox(height: 2),
            Semantics(
              header: true,
              child: FitWords(
                child: Text(
                  _headline(context, store, late, now),
                  style: GText.display.tint(late > Duration.zero ? GColors.brick : GColors.ink),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  String _headline(BuildContext context, GryffStore store, Duration late, DateTime now) {
    if (order.end == OrderEnd.declined) return context.tr('Declined', 'Abgelehnt');
    if (order.end == OrderEnd.cancelled) return context.tr('Cancelled', 'Storniert');
    if (late > Duration.zero) {
      final time = minutesLabel(context, late);
      return context.tr('$time late', '$time zu spät');
    }
    switch (Stage.of(order)) {
      case Stage.fresh:
        return context.tr('New', 'Neu');
      case Stage.kitchen:
        final time = minutesLabel(context, order.cookLeftAt(now));
        return context.tr('Ready in $time', 'Fertig in $time');
      case Stage.ready:
        return context.tr('Food is ready', 'Essen ist fertig');
      case Stage.onTheWay:
        if (order.courierState == CourierState.atCustomer) return context.tr('At the door', 'An der Tür');
        final time = minutesLabel(context, store.etaOf(order));
        return context.tr('With the customer in $time', 'In $time beim Gast');
      case Stage.done:
        return order.pickup ? context.tr('Picked up', 'Abgeholt') : context.tr('Delivered', 'Geliefert');
    }
  }
}

class _Delivery extends StatelessWidget {
  const _Delivery(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    if (order.needsCourier) {
      final refused = lastRefusal(order) != null;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: refused
            ? CourierLine(order)
            : NoteBox(
                context.tr(
                  'Nobody has been asked to deliver yet.',
                  'Noch niemand ist für die Lieferung angefragt.',
                ),
                icon: Icons.pedal_bike_rounded,
                tone: GTone.waiting,
              ),
      );
    }
    final company = store.partnerOf(order);
    final person = store.courierOf(order);
    final contact = company?.name ?? person?.name;
    final running = order.active && order.courierState != CourierState.offered;
    final canTakeBack = running && order.kitchen != KitchenState.handedOver;
    return OrderBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CourierLine(order, framed: false),
          if (company != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Your price for this delivery', 'Dein Preis für diese Lieferung'),
                    style: GText.small,
                  ),
                ),
                Text(chf(_price), style: GText.number),
              ],
            ),
          ],
          if (running && contact != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GButton(
                    context.tr('Call $contact', '$contact anrufen'),
                    kind: GButtonKind.soft,
                    icon: Icons.call_rounded,
                    onPressed: () => showCall(context, name: contact, phone: company?.phone ?? person!.phone),
                  ),
                ),
                if (canTakeBack) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: GButton(
                      context.tr('Take back', 'Zurückziehen'),
                      kind: GButtonKind.soft,
                      onPressed: () => takeBack(context, order),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  double get _price => partnerPriceOf(order);
}
