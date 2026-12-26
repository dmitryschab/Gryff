import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import 'info_sheet.dart';

/// Delivery or pickup, and what each of them means in time and money.
class OrderFacts extends StatelessWidget {
  const OrderFacts(this.restaurant, {super.key});

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final store = GryffScope.of(context);
    final pickup = store.draft.pickup;
    final quote = store.quote(r, pickup: pickup);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!store.isOpen(r.id)) ...[
            _Closed(r),
            const SizedBox(height: GSpace.l),
          ],
          _row([
            _fact(
              context,
              rangeLabel(context, quote),
              pickup
                  ? context.tr('until ready', 'bis es bereit ist')
                  : context.tr('to your door', 'bis zu dir'),
            ),
            if (pickup)
              _fact(
                context,
                metersLabel(quote.meters),
                context.tr('to walk', 'zu Fuss'),
              )
            else
              _fact(
                context,
                chf(quote.deliveryFee),
                context.tr('delivery', 'Lieferung'),
              ),
            _fact(
              context,
              pickup || r.minOrder == 0
                  ? context.tr('None', 'Keiner')
                  : chf(r.minOrder),
              context.tr('minimum order', 'Mindestwert'),
            ),
          ]),
          const SizedBox(height: GSpace.l),
          GSegmented<bool>(
            value: pickup,
            onChanged: (value) =>
                GryffScope.read(context)
                    .update(() => store.draft.pickup = value),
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
          if (r.minOrder > 0 && !pickup) ...[
            const SizedBox(height: GSpace.m),
            Text(
              smallOrderText(context, r),
              style: GText.small.secondary(context),
            ),
          ],
        ],
      ),
    );
  }

  /// The three facts over the whole width. With large text all of them shrink
  /// together, so that they stay equal.
  Widget _row(List<Widget> facts) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: box.maxWidth),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: GSpace.l,
          children: facts,
        ),
      ),
    ),
  );

  Widget _fact(BuildContext context, String value, String name) =>
      MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: GText.number.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(name, style: GText.small.secondary(context)),
          ],
        ),
      );
}

class _Closed extends StatelessWidget {
  const _Closed(this.r);

  final Restaurant r;

  @override
  Widget build(BuildContext context) => GCard(
    color: context.palette.fill,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.schedule_rounded),
        const SizedBox(width: GSpace.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Closed right now', 'Gerade geschlossen'),
                style: GText.bodyStrong,
              ),
              Text(
                hoursOf(r) == null
                    ? context.tr(
                        'You can look at the menu. Orders are not possible at the moment.',
                        'Du kannst die Speisekarte anschauen. Bestellen geht im Moment nicht.',
                      )
                    : context.tr(
                        'You can look at the menu. Usual hours: ${hoursOf(r)}',
                        'Du kannst die Speisekarte anschauen. Übliche Zeiten: ${hoursOf(r)}',
                      ),
                style: GText.small.secondary(context),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
