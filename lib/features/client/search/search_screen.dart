import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import '../common/nav.dart';
import '../common/restaurant_card.dart';
import '../discover/picks.dart';
import 'search_query.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.query,
    required this.focus,
    required this.bottomInset,
  });

  final SearchQuery query;
  final FocusNode focus;
  final double bottomInset;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _field = TextEditingController(text: widget.query.text);

  @override
  void initState() {
    super.initState();
    widget.query.addListener(_sync);
  }

  /// The query can change from outside, for example with a tap on a category.
  void _sync() {
    if (_field.text != widget.query.text) _field.text = widget.query.text;
    setState(() {});
  }

  @override
  void dispose() {
    widget.query.removeListener(_sync);
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.query;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: GField(
              controller: _field,
              focusNode: widget.focus,
              hint: context.tr('Restaurant or dish', 'Restaurant oder Gericht'),
              icon: Icons.search_rounded,
              textInputAction: TextInputAction.search,
              onChanged: (value) => q.change(() => q.text = value),
              trailing: q.text.isEmpty
                  ? null
                  : GIconButton(
                      Icons.close_rounded,
                      label: context.tr('Clear the text', 'Text löschen'),
                      onPressed: () => q.change(() => q.text = ''),
                    ),
            ),
          ),
          _Filters(q),
          Expanded(
            child: q.isEmpty
                ? _CategoryGrid(q, bottomInset: widget.bottomInset)
                : _Results(q, bottomInset: widget.bottomInset),
          ),
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters(this.q);

  final SearchQuery q;

  @override
  Widget build(BuildContext context) {
    final category = q.category;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: GSpace.page,
      child: Row(
        spacing: 8,
        children: [
          if (category != null)
            GChip(
              categories[category]!.of(context),
              icon: Icons.close_rounded,
              selected: true,
              onTap: () => q.change(() => q.category = null),
            ),
          GChip.filter(
            context.tr('Under 30 minutes', 'Unter 30 Minuten'),
            selected: q.quick,
            onTap: () => q.change(() => q.quick = !q.quick),
          ),
          GChip.filter(
            context.tr('Vegetarian', 'Vegetarisch'),
            selected: q.vegetarian,
            onTap: () => q.change(() => q.vegetarian = !q.vegetarian),
          ),
          GChip.filter(
            context.tr('Vegan', 'Vegan'),
            selected: q.vegan,
            onTap: () => q.change(() => q.vegan = !q.vegan),
          ),
          GChip.filter(
            context.tr('Open now', 'Jetzt offen'),
            selected: q.openNow,
            onTap: () => q.change(() => q.openNow = !q.openNow),
          ),
        ],
      ),
    );
  }
}

/// Before typing: every kind of food as a block of colour with its plate.
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid(this.q, {required this.bottomInset});

  final SearchQuery q;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final plates = categoryPlates(GryffScope.of(context));
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 116,
      ),
      itemCount: plates.length,
      itemBuilder: (context, i) {
        final (id, dish, r) = plates[i];
        return GTap(
          onTap: () => q.change(() => q.category = id),
          focusRadius: GRadius.cardAll,
          builder: (context, pressed) => ClipRRect(
            borderRadius: GRadius.cardAll,
            child: ColoredBox(
              color: pressedShade(r.color, pressed),
              child: Stack(
                children: [
                  Positioned(
                    right: -34,
                    bottom: -38,
                    child: PlateImage(dish.image, size: 124),
                  ),
                  Positioned(
                    left: 14,
                    top: 12,
                    right: 14,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        categories[id]!.of(context),
                        maxLines: 1,
                        style: GText.heading.onPlate,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.q, {required this.bottomInset});

  final SearchQuery q;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final (:restaurants, :dishes) = q.run(store);
    if (restaurants.isEmpty && dishes.isEmpty) {
      final text = q.text.trim();
      return EmptyState(
        icon: Icons.search_rounded,
        message: text.isEmpty
            ? context.tr(
                'No restaurant matches all of these filters.',
                'Kein Restaurant passt zu allen Filtern.',
              )
            : context.tr(
                'Nothing found for “$text”. Try a dish such as “ramen” or a kitchen such as “Thai”.',
                'Nichts gefunden für «$text». Versuch es mit einem Gericht wie «Ramen» oder einer Küche wie «Thai».',
              ),
        actionLabel: context.tr('Show everything', 'Alles zeigen'),
        onAction: q.clear,
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: 24 + bottomInset),
      children: [
        if (restaurants.isNotEmpty) ...[
          SectionHeader(
            context.tr('Restaurants', 'Restaurants'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          ),
          for (final r in restaurants) _RestaurantRow(r),
        ],
        if (dishes.isNotEmpty) ...[
          SectionHeader(
            context.tr('Dishes', 'Gerichte'),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
          ),
          for (final d in dishes) _DishRow(d),
        ],
      ],
    );
  }
}

class _RestaurantRow extends StatelessWidget {
  const _RestaurantRow(this.r);

  final Restaurant r;

  @override
  Widget build(BuildContext context) {
    final open = GryffScope.of(context).isOpen(r.id);
    return GTap(
      onTap: () => openRestaurant(context, r),
      builder: (context, pressed) => Container(
        color: pressed ? const Color(0x0D000000) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            Opacity(
              opacity: open ? 1 : 0.45,
              child: ClipRRect(
                borderRadius: GRadius.controlAll,
                child: Container(
                  width: 84,
                  height: 84,
                  color: r.color,
                  child: OverflowBox(
                    maxWidth: 104,
                    maxHeight: 104,
                    alignment: const Alignment(-0.4, -0.4),
                    child: PlateImage(r.heroPlates.firstOrNull, size: 104),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(r.name, style: GText.subheading)),
                      const SizedBox(width: 8),
                      Rating(r.rating),
                    ],
                  ),
                  Text(
                    r.cuisine.of(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GText.small.secondary(context),
                  ),
                  const SizedBox(height: 2),
                  if (open)
                    RestaurantFacts(r)
                  else
                    StatusTag(
                      context.tr('Closed right now', 'Gerade geschlossen'),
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

class _DishRow extends StatelessWidget {
  const _DishRow(this.dish);

  final Dish dish;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(dish.restaurantId);
    final soldOut = store.soldOut.contains(dish.id);
    return GTap(
      onTap: () => openRestaurant(context, r, dish: dish),
      builder: (context, pressed) => Container(
        color: pressed ? const Color(0x0D000000) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dish.name.of(context), style: GText.bodyStrong),
                  Text(
                    dish.alcohol > 0
                        ? '${r.name}, ${context.tr('from ${dish.alcohol}', 'ab ${dish.alcohol}')}'
                        : r.name,
                    style: GText.small.secondary(context),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    soldOut
                        ? context.tr('Sold out today', 'Heute ausverkauft')
                        : chf(store.priceOf(dish)),
                    style: GText.number.copyWith(
                      fontSize: 14,
                      color: soldOut ? context.palette.bad : null,
                    ),
                  ),
                ],
              ),
            ),
            if (dish.image != null) ...[
              const SizedBox(width: 14),
              PlateImage(dish.image, size: 76),
            ],
          ],
        ),
      ),
    );
  }
}
