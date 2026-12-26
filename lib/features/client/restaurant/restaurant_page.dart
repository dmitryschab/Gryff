import 'package:flutter/rendering.dart';

import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../basket/basket_bar.dart';
import '../common/dish_tile.dart';
import '../common/nav.dart';
import '../dish/dish_sheet.dart';
import 'dish_row.dart';
import 'info_sheet.dart';
import 'menu_tabs.dart';
import 'order_facts.dart';
import 'restaurant_header.dart';

class RestaurantPage extends StatefulWidget {
  const RestaurantPage({super.key, required this.restaurantId, this.openDish});

  final String restaurantId;

  /// Opens at once, for a tap on a dish somewhere else.
  final Dish? openDish;

  @override
  State<RestaurantPage> createState() => _RestaurantPageState();
}

class _RestaurantPageState extends State<RestaurantPage> {
  final _scroll = ScrollController();
  final _bar = GlobalKey();
  late final Restaurant _r = GryffScope.read(context)
      .restaurant(widget.restaurantId);

  /// Read anew, the restaurant may state facts of a dish while this is open.
  List<Dish> get _popular => _r.dishes.where((d) => d.popular).toList();
  late final List<GlobalKey> _parts = [
    if (_popular.isNotEmpty) GlobalKey(),
    for (final _ in _r.menu) GlobalKey(),
  ];
  int _tab = 0;

  /// While the page runs to a tapped tab, the scroll does not change the tab.
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_follow);
    final dish = widget.openDish;
    if (dish == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _open(dish);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scroll offset at which a part stands right below the tabs.
  double _offsetOf(int part) {
    final box = _parts[part].currentContext!.findRenderObject()!;
    final offset = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0);
    return offset.offset.clamp(0, _scroll.position.maxScrollExtent);
  }

  void _follow() {
    if (_jumping) return;
    var tab = 0;
    for (var i = 1; i < _parts.length; i++) {
      if (_offsetOf(i) > _scroll.offset + 24) break;
      tab = i;
    }
    if (_scroll.offset >= _scroll.position.maxScrollExtent) {
      tab = _parts.length - 1;
    }
    if (tab != _tab) setState(() => _tab = tab);
  }

  Future<void> _jump(int part) async {
    setState(() => _tab = part);
    _jumping = true;
    final to = _offsetOf(part);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(to);
    } else {
      await _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
      );
    }
    _jumping = false;
  }

  /// Dish sheet, question about the old basket, flight into the bar.
  Future<void> _open(Dish dish) async {
    final pick = await showDishSheet(context, dish);
    if (pick == null || !mounted) return;
    if (!await mayFillBasket(context, _r.id) || !mounted) return;
    final store = GryffScope.read(context);
    if (dish.image != null) {
      await FlyingPlate.launch(
        context,
        image: dish.image,
        from: pick.from,
        to: _basketSpot(),
      );
    }
    store.addToBasket(pick.line);
  }

  /// The number in the bar, or where it is going to be.
  Rect _basketSpot() {
    final bar = _bar.currentContext;
    final rect = bar == null ? null : globalRectOf(bar);
    if (rect != null && rect.height > 0) {
      return Rect.fromLTWH(rect.left + 12, rect.top + 12, 36, 36);
    }
    final page = globalRectOf(context)!;
    final safe = MediaQuery.paddingOf(context).bottom;
    return Rect.fromLTWH(32, page.bottom - safe - 60, 36, 36);
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final media = MediaQuery.of(context);
    final showBar = store.basketRestaurantId == _r.id && store.basketCount > 0;
    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: RestaurantHeader(
                  restaurant: _r,
                  safeTop: media.padding.top,
                  scaler: media.textScaler,
                  onInfo: () => showRestaurantInfo(context, _r),
                ),
              ),
              SliverToBoxAdapter(child: OrderFacts(_r)),
              SliverPersistentHeader(
                pinned: true,
                delegate: MenuTabs(
                  labels: [
                    if (_popular.isNotEmpty) context.tr('Popular', 'Beliebt'),
                    for (final s in _r.menu) s.name.of(context),
                  ],
                  index: _tab,
                  scaler: media.textScaler,
                  onTap: _jump,
                ),
              ),
              if (_popular.isNotEmpty)
                SliverToBoxAdapter(key: _parts.first, child: _popularPart()),
              for (final (i, s) in _r.menu.indexed)
                SliverToBoxAdapter(
                  key: _parts[i + (_popular.isEmpty ? 0 : 1)],
                  child: _section(s),
                ),
              SliverToBoxAdapter(
                child: SizedBox(height: 112 + media.padding.bottom),
              ),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: media.padding.bottom + 12,
            child: AnimatedSlide(
              offset: Offset(0, showBar ? 0 : 2.5),
              duration: media.disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: BasketBar(key: _bar),
            ),
          ),
        ],
      ),
    );
  }

  /// The tab above names it already.
  Widget _popularPart() => Padding(
    padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
    child: SideScroll(
      children: [
        for (final d in _popular)
          DishTile(dish: d, width: 232, onTap: () => _open(d)),
      ],
    ),
  );

  Widget _section(MenuSection s) {
    final age = s.dishes.fold(0, (a, d) => d.alcohol > a ? d.alcohol : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          s.name.of(context),
          subtitle: age == 0
              ? null
              : GryffScope.of(context).draft.pickup
              ? context.tr(
                  '$age+ only. Your ID is checked at the counter.',
                  'Ab $age. An der Theke wird dein Ausweis geprüft.',
                )
              : context.tr(
                  '$age+ only. Your ID is checked at the door.',
                  'Ab $age. An der Tür wird dein Ausweis geprüft.',
                ),
        ),
        GRowGroup(
          children: [
            for (final d in s.dishes) DishRow(dish: d, onTap: () => _open(d)),
          ],
        ),
      ],
    );
  }
}
