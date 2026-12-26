import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../widgets/page_frame.dart';
import 'dish_sheet.dart';

Future<void> openMenuPreview(BuildContext context, Restaurant r) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _MenuPreview(r)));

/// The restaurant page as a customer meets it. Looking only, nothing to order.
class _MenuPreview extends StatelessWidget {
  const _MenuPreview(this.restaurant);

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = restaurant;
    final quote = store.quote(r);
    final safe = MediaQuery.paddingOf(context);
    final rows = <Widget>[
      _Head(r),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _Fact(
                  context.tr('${quote.range.$1}–${quote.range.$2} min', '${quote.range.$1}–${quote.range.$2} Min.'),
                  context.tr('to the door', 'bis zur Tür'),
                ),
                _Fact(chf(quote.deliveryFee), context.tr('delivery', 'Lieferung')),
                _Fact(
                  r.minOrder == 0 ? context.tr('None', 'Keiner') : chf(r.minOrder),
                  context.tr('minimum order', 'Mindestwert'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              context.tr('Sold by ${r.name}', 'Verkauft von ${r.name}'),
              style: GText.small.secondary(context),
            ),
          ],
        ),
      ),
      for (final section in r.menu) ...[
        SectionHeader(section.name.of(context)),
        for (final dish in section.dishes) _PreviewRow(dish, color: r.color),
      ],
    ];
    return Scaffold(
      body: Stack(
        children: [
          ListView.builder(
            padding: EdgeInsets.only(bottom: 24 + safe.bottom),
            itemCount: rows.length,
            itemBuilder: (context, i) => rows[i],
          ),
          Positioned(
            left: 12,
            right: 16,
            top: 12 + safe.top,
            child: Row(
              children: [
                const BackAction(kind: GIconButtonKind.floating),
                const Spacer(),
                MapPill(context.tr('Preview', 'Vorschau'), icon: Icons.visibility_outlined),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The colour, the plates and the name on top of the page.
class _Head extends StatelessWidget {
  const _Head(this.restaurant);

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final top = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: ColoredBox(
        color: r.color,
        child: Stack(
          children: [
            Positioned(
              right: -78,
              top: top - 52,
              child: PlateImage(r.heroPlates.elementAtOrNull(0), size: 312),
            ),
            Positioned(
              left: -52,
              top: top + 76,
              child: PlateImage(r.heroPlates.elementAtOrNull(1), size: 164),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 276, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FitWords(child: Text(r.name, style: GText.display.onPlate)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 14,
                    children: [
                      Text(r.cuisine.of(context), style: GText.small.onPlate),
                      InfoBit(
                        Icons.star_rounded,
                        '${r.rating.toStringAsFixed(1)} (${r.ratingCount})',
                        color: GColors.ink,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: GText.subheading)),
        FitWords(child: Text(label, style: GText.small.secondary(context))),
      ],
    ),
  );
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow(this.dish, {required this.color});

  final Dish dish;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final gone = store.soldOut.contains(dish.id);
    return GTap(
      onTap: () => _showPreviewDish(context, dish, color),
      builder: (context, pressed) => Container(
        color: pressed ? GColors.mist : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dish.name.of(context),
                    style: GText.subheading.tint(gone ? GColors.slate : GColors.ink),
                  ),
                  Text(
                    dish.desc.of(context),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GText.small.secondary(context),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(chf(store.priceOf(dish)), style: GText.number),
                      if (gone) StatusTag(context.tr('Sold out', 'Ausverkauft'), tone: GTone.bad),
                      if (dish.alcohol > 0)
                        StatusTag(
                          context.tr('From ${dish.alcohol}', 'Ab ${dish.alcohol}'),
                          tone: GTone.strong,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (dish.image != null) ...[
              const SizedBox(width: 16),
              Opacity(opacity: gone ? 0.4 : 1, child: PlateImage(dish.image, size: 92)),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _showPreviewDish(BuildContext context, Dish dish, Color color) => showGSheet<void>(
  context,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (dish.image != null) ...[
        PlateStage(color: color, plates: [dish.image], layout: PlateLayout.hero, height: 230),
        const SizedBox(height: 18),
      ],
      FitWords(child: Text(dish.name.of(context), style: GText.title)),
      const SizedBox(height: 6),
      Text(dish.desc.of(context), style: GText.body),
      const SizedBox(height: 8),
      Text(chf(GryffScope.of(context).priceOf(dish)), style: GText.heading),
      const Divider(height: 32),
      DishFacts(dish, forCustomer: true),
    ],
  ),
  footer: (context) => GButton(
    context.tr('Close', 'Schliessen'),
    kind: GButtonKind.soft,
    onPressed: () => Navigator.of(context).pop(),
  ),
);
