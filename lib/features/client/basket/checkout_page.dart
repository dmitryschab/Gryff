import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/pricing.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../address/address_sheet.dart';
import '../address/pins.dart';
import '../common/labels.dart';
import '../common/sheets.dart';
import '../dish/food_facts.dart';
import '../tracking/tracking_page.dart';
import 'basket_page.dart';
import 'handover_part.dart';
import 'payment_sheet.dart';
import 'preview.dart';
import 'price_list.dart';

/// Everything that is left to decide, on one page and changeable until the
/// final button.
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  bool _paying = false;

  Future<void> _pay() async {
    final store = GryffScope.read(context);
    final navigator = Navigator.of(context);
    setState(() => _paying = true);
    // The time a payment takes in the real world.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    if (!store.isOpen(store.basketRestaurantId!) ||
        soldOutLines(store).isNotEmpty) {
      setState(() => _paying = false);
      return;
    }
    final draft = store.draft;
    final order = store.placeOrder(
      pickup: draft.pickup,
      tip: draft.tip,
      leaveAtDoor: canLeaveAtDoor(store) && draft.leaveAtDoor,
      kitchenNote: draft.kitchenNote.trim(),
      courierNote: draft.courierNote.trim(),
    );
    store.draft = CheckoutDraft();
    await navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => TrackingPage(orderId: order.id)),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    // The basket is empty for a moment while the next page slides in.
    if (store.basketRestaurantId == null) return const Scaffold();
    final order = previewOrder(store);
    final r = store.restaurant(order.restaurantId);
    final open = store.isOpen(r.id);
    final gone = soldOutLines(store);
    return Scaffold(
      appBar: AppBar(
        leading: Center(
          child: GIconButton(
            Icons.arrow_back_rounded,
            label: context.tr('Back', 'Zurück'),
            onPressed: _paying ? null : () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(context.tr('Checkout', 'Kasse')),
        titleSpacing: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: GSegmented<bool>(
                    value: order.pickup,
                    onChanged: (value) =>
                        store.update(() => store.draft.pickup = value),
                    segments: [
                      GSegment(
                        false,
                        context.tr('Delivery', 'Lieferung'),
                        icon: Icons.pedal_bike_rounded,
                      ),
                      GSegment(
                        true,
                        context.tr('Pickup', 'Abholen'),
                        icon: Icons.storefront_rounded,
                      ),
                    ],
                  ),
                ),
                _Where(order: order, restaurant: r),
                HandoverPart(order: order),
                if (order.minAge > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: AgeNote(order.minAge, pickup: order.pickup),
                  ),
                SectionHeader(context.tr('Payment', 'Zahlung')),
                GRow(
                  icon: payIcon(store.payWith),
                  title: store.payWith.label(context),
                  onTap: () => choosePayment(context),
                ),
                if (!order.pickup) const _Tip(),
                SectionHeader(
                  context.tr('Your order', 'Deine Bestellung'),
                  action: context.tr('Change', 'Ändern'),
                  onAction: () => Navigator.of(context).pop(),
                ),
                Padding(
                  padding: GSpace.page,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        linesLabel(context, order.lines),
                        style: GText.body.secondary(context),
                      ),
                      const SizedBox(height: GSpace.l),
                      PriceList(order, explain: true),
                      const SizedBox(height: GSpace.l),
                      Text(
                        order.pickup
                            ? context.tr(
                                'Sold by ${r.name}. You collect it there.',
                                'Verkauft von ${r.name}. Du holst es dort ab.',
                              )
                            : context.tr(
                                'Sold by ${r.name}, delivered by ${r.name} or a delivery partner.',
                                'Verkauft von ${r.name}, geliefert von ${r.name} oder einem Lieferpartner.',
                              ),
                        style: GText.smallStrong,
                      ),
                      const _LegalLine(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          BottomAction(
            note: !open
                ? context.tr(
                    '${r.name} has just closed. Your basket stays here.',
                    '${r.name} hat gerade geschlossen. Dein Warenkorb bleibt hier.',
                  )
                : gone.isNotEmpty
                ? context.tr(
                    '${gone.first.dish.name.of(context)} has just sold out. Go back and take it out.',
                    '${gone.first.dish.name.of(context)} ist gerade ausverkauft. Geh zurück und nimm es raus.',
                  )
                : null,
            child: GButton(
              context.tr(
                'Order and pay ${amount(order.total)}',
                'Bestellen und ${amount(order.total)} zahlen',
              ),
              busy: _paying,
              onPressed: open && gone.isEmpty ? _pay : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the food goes, or where to collect it, with a small map.
class _Where extends StatelessWidget {
  const _Where({required this.order, required this.restaurant});

  final Order order;
  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = restaurant;
    final place = store.address;
    final minutes = store.quote(r, pickup: order.pickup);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: GRadius.cardAll,
            child: SizedBox(
              height: 148,
              child: GryffMap(
                // A new address needs a new first view.
                key: ValueKey((order.pickup, place.line)),
                interactive: false,
                center: order.pickup ? r.position : place.position,
                zoom: 15.6,
                layers: [
                  PinLayer(
                    pins: [
                      order.pickup ? restaurantPin(r) : homePin(place.position),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: GSpace.xs),
          if (order.pickup)
            GRow(
              icon: Icons.storefront_outlined,
              title: r.address,
              subtitle: context.tr(
                'Ready in ${rangeLabel(context, minutes)}',
                'Bereit in ${rangeLabel(context, minutes)}',
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
            )
          else
            GRow(
              icon: Icons.place_outlined,
              title: streetOf(place),
              subtitle: [
                if (place.hint.isNotEmpty) hintOf(context, place),
                context.tr(
                  'With you in ${rangeLabel(context, minutes)}',
                  'Bei dir in ${rangeLabel(context, minutes)}',
                ),
              ].join('\n'),
              padding: const EdgeInsets.symmetric(vertical: 10),
              onTap: () => chooseAddress(context),
            ),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip();

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          context.tr('Tip for the courier', 'Trinkgeld für den Kurier'),
          subtitle: context.tr('Only if you like', 'Nur wenn du magst'),
        ),
        Padding(
          padding: GSpace.page,
          child: Wrap(
            spacing: 8,
            children: [
              for (final tip in Pricing.tips)
                GChip(
                  tip == 0 ? context.tr('None', 'Keins') : chf(tip),
                  selected: store.draft.tip == tip,
                  onTap: () => store.update(() => store.draft.tip = tip),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegalLine extends StatelessWidget {
  const _LegalLine();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: GSpace.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(
            'With your order you accept the terms.',
            'Mit der Bestellung nimmst du die AGB an.',
          ),
          style: GText.small.secondary(context),
        ),
        Wrap(
          spacing: 20,
          children: [
            for (final which in LegalText.values)
              GTextAction(
                legalTitle(context, which),
                alignment: Alignment.centerLeft,
                onTap: () => showLegal(context, which),
              ),
          ],
        ),
      ],
    ),
  );
}
