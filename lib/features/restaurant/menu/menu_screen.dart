import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../restaurant_app.dart';
import '../words.dart';
import 'dish_sheet.dart';
import 'menu_preview.dart';

enum _Filter { all, missing, soldOut }

/// The menu as the operator keeps it: what is sold out, what it costs and
/// which facts are still missing.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  _Filter _filter = _Filter.all;
  final _query = TextEditingController();

  String get _search => _query.text.trim().toLowerCase();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _shows(GryffStore store, Dish d) {
    final fits = switch (_filter) {
      _Filter.all => true,
      _Filter.missing => needsFacts(d),
      _Filter.soldOut => store.soldOut.contains(d.id),
    };
    if (!fits || _search.isEmpty) return fits;
    return d.name.of(context).toLowerCase().contains(_search);
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(store.operatorRestaurantId);
    final all = r.dishes.toList();
    final missing = all.where(needsFacts).length;
    final gone = all.where((d) => store.soldOut.contains(d.id)).length;
    final wide = MediaQuery.sizeOf(context).width >= tabletWidth;

    final rows = <Widget>[
      SectionHeader(
        context.tr('Menu', 'Speisekarte'),
        subtitle: context.tr('Switch off what is sold out', 'Schalte aus, was ausverkauft ist'),
        action: context.tr('Preview', 'Vorschau'),
        onAction: () => openMenuPreview(context, r),
      ),
      if (missing > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: _GoLive(
            missing: missing,
            all: all.length,
            onShow: _filter == _Filter.missing ? null : () => setState(() => _filter = _Filter.missing),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _SearchField(controller: _query, onChanged: (_) => setState(() {})),
      ),
      const SizedBox(height: 6),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          spacing: 8,
          children: [
            for (final (value, label, count) in [
              (_Filter.all, context.tr('All', 'Alle'), all.length),
              (_Filter.missing, context.tr('Details missing', 'Angaben fehlen'), missing),
              (_Filter.soldOut, context.tr('Sold out', 'Ausverkauft'), gone),
            ])
              GChip(
                label,
                count: count,
                selected: _filter == value,
                onTap: () => setState(() => _filter = value),
              ),
          ],
        ),
      ),
    ];
    final head = rows.length;
    for (final section in r.menu) {
      final dishes = section.dishes.where((d) => _shows(store, d)).toList();
      if (dishes.isEmpty) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
          child: Semantics(header: true, child: Text(section.name.of(context), style: GText.heading)),
        ),
      );
      for (var i = 0; i < dishes.length; i += wide ? 2 : 1) {
        Widget tile(int i) => _DishTile(dishes[i], color: r.color);
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: wide
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        Expanded(child: tile(i)),
                        Expanded(child: i + 1 < dishes.length ? tile(i + 1) : const SizedBox()),
                      ],
                    ),
                  )
                : tile(i),
          ),
        );
      }
    }
    if (rows.length == head) rows.add(_Nothing(filter: _filter, searching: _search.isNotEmpty));
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: rows.length,
      itemBuilder: (context, i) => rows[i],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(color: GColors.paper, borderRadius: GRadius.controlAll),
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      style: GText.body,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        border: InputBorder.none,
        prefixIcon: const Icon(Icons.search_rounded, color: GColors.ink),
        hintText: context.tr('Find a dish', 'Gericht suchen'),
        hintStyle: GText.body.secondary(context),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    ),
  );
}

/// How many dishes still lack allergens or origin.
class _GoLive extends StatelessWidget {
  const _GoLive({required this.missing, required this.all, required this.onShow});

  final int missing;
  final int all;
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context) => GCard(
    color: GColors.goldSoft,
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('Details are missing for $missing of $all dishes', 'Bei $missing von $all Gerichten fehlen Angaben'),
          style: GText.subheading,
        ),
        const SizedBox(height: 4),
        Text(
          context.tr(
            'Allergens and the origin of meat and fish are needed before you go live.',
            'Allergene und die Herkunft von Fleisch und Fisch brauchst du, bevor du startest.',
          ),
          style: GText.small,
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (all - missing) / all,
            minHeight: 8,
            color: GColors.ink,
            backgroundColor: GColors.paper,
            semanticsLabel: context.tr('Dishes with all facts', 'Gerichte mit allen Angaben'),
          ),
        ),
        if (onShow != null)
          Align(
            alignment: Alignment.centerLeft,
            child: GTextAction(
              context.tr('Show these dishes', 'Diese Gerichte zeigen'),
              onTap: onShow,
              alignment: Alignment.centerLeft,
            ),
          )
        else
          const SizedBox(height: 4),
      ],
    ),
  );
}

class _DishTile extends StatelessWidget {
  const _DishTile(this.dish, {required this.color});

  final Dish dish;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final gone = store.soldOut.contains(dish.id);
    final name = dish.name.of(context);
    return GCard(
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(
            child: GTap(
              onTap: () => showDish(context, dish),
              builder: (context, pressed) => Container(
                color: pressed ? GColors.mist : null,
                constraints: const BoxConstraints(minHeight: 88),
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: GText.bodyStrong.tint(gone ? GColors.slate : GColors.ink)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(chf(store.priceOf(dish)), style: GText.number.secondary(context)),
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
                      const SizedBox(width: 10),
                      Opacity(
                        opacity: gone ? 0.4 : 1,
                        child: _Crop(dish.image!, color: color),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          GSwitch(
            value: !gone,
            label: context.tr('$name available', '$name verfügbar'),
            onChanged: (value) => GryffScope.read(context).setSoldOut(dish.id, !value),
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}

/// A plate cut by the edge of its colour.
class _Crop extends StatelessWidget {
  const _Crop(this.image, {required this.color});

  final String image;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.all(Radius.circular(14)),
    child: Container(
      width: 72,
      height: 68,
      color: color,
      padding: const EdgeInsets.only(left: 9, top: 9),
      child: OverflowBox(
        maxWidth: 88,
        maxHeight: 88,
        alignment: Alignment.topLeft,
        child: PlateImage(image, size: 88),
      ),
    ),
  );
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.filter, required this.searching});

  final _Filter filter;
  final bool searching;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: searching ? Icons.search_off_rounded : Icons.check_rounded,
    message: searching
        ? context.tr('No dish with this name here.', 'Hier gibt es kein Gericht mit diesem Namen.')
        : filter == _Filter.missing
        ? context.tr('Every dish has its details.', 'Alle Gerichte haben ihre Angaben.')
        : context.tr('Everything is available.', 'Alles ist verfügbar.'),
  );
}
