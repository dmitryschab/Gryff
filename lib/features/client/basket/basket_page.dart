import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import '../common/nav.dart';
import '../dish/dish_sheet.dart';
import 'basket_line.dart';
import 'checkout_page.dart';
import 'preview.dart';
import 'price_list.dart';

class BasketPage extends StatelessWidget {
  const BasketPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final id = store.basketRestaurantId;
    return Scaffold(
      appBar: AppBar(
        leading: Center(
          child: GIconButton(
            Icons.arrow_back_rounded,
            label: context.tr('Back', 'Zurück'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(context.tr('Basket', 'Warenkorb')),
        titleSpacing: 0,
      ),
      body: id == null
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              message: context.tr(
                'Your basket is empty. Pick something you like.',
                'Dein Warenkorb ist leer. Such dir etwas Feines aus.',
              ),
              actionLabel: context.tr('Back to the food', 'Zurück zum Essen'),
              onAction: () => Navigator.of(context).pop(),
            )
          : _Filled(store.restaurant(id)),
    );
  }
}

class _Filled extends StatelessWidget {
  const _Filled(this.r);

  final Restaurant r;

  Future<void> _addDrink(BuildContext context, Dish dish) async {
    final pick = await showDishSheet(context, dish);
    if (pick != null && context.mounted) {
      GryffScope.read(context).addToBasket(pick.line);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final order = previewOrder(store);
    final gone = soldOutLines(store);
    final open = store.isOpen(r.id);
    final drinks = softDrinks(r)
        .where(
          (d) =>
              !store.soldOut.contains(d.id) &&
              !store.basket.any((l) => l.dish.id == d.id),
        )
        .toList();
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: FitWords(child: Text(r.name, style: GText.display)),
              ),
              for (final line in store.basket)
                BasketLine(
                  line: line,
                  soldOut: store.soldOut.contains(line.dish.id),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: GButton(
                  context.tr('Add more dishes', 'Weitere Gerichte'),
                  kind: GButtonKind.soft,
                  icon: Icons.add_rounded,
                  onPressed: () => _more(context),
                ),
              ),
              if (drinks.isNotEmpty) ...[
                SectionHeader(
                  context.tr('Something to drink?', 'Etwas zu trinken?'),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: GSpace.page,
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final d in drinks)
                        GChip(
                          '${d.name.of(context)}  ${chf(store.priceOf(d))}',
                          icon: Icons.add_rounded,
                          selected: false,
                          onTap: () => _addDrink(context, d),
                        ),
                    ],
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: PriceList(order, explain: true),
              ),
            ],
          ),
        ),
        BottomAction(
          note: !open
              ? context.tr(
                  '${r.name} is closed right now. Your basket stays here.',
                  '${r.name} hat gerade geschlossen. Dein Warenkorb bleibt hier.',
                )
              : gone.isNotEmpty
              ? context.tr(
                  'Remove what is sold out, then go on.',
                  'Nimm raus, was ausverkauft ist, dann geht es weiter.',
                )
              : null,
          child: GButton(
            context.tr('Go to checkout', 'Zur Kasse'),
            trailing: chf(order.total),
            onPressed: !open || gone.isNotEmpty
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CheckoutPage(),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  /// Back to the menu, or to it for the first time from another tab.
  void _more(BuildContext context) {
    final navigator = Navigator.of(context);
    var menuBelow = false;
    navigator.popUntil((route) {
      if (route.settings.name == restaurantRoute(r.id)) menuBelow = true;
      return menuBelow || route.isFirst;
    });
    if (!menuBelow) openRestaurant(navigator.context, r);
  }
}

/// The main action of a page, fixed to its lower edge.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child, this.note});

  final Widget child;
  final String? note;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.background,
      border: Border(top: BorderSide(color: context.palette.line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(note!, style: GText.smallStrong),
              ),
            child,
          ],
        ),
      ),
    ),
  );
}
