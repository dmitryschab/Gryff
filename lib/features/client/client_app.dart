import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import 'basket/basket_bar.dart';
import 'common/nav.dart';
import 'discover/discover_screen.dart';
import 'orders/orders_screen.dart';
import 'orders/sample_orders.dart';
import 'profile/profile_screen.dart';
import 'search/search_query.dart';
import 'search/search_screen.dart';
import 'tracking/live_card.dart';

enum _Tab { discover, search, orders, profile }

/// The customer: four tabs, with the running order and the basket always in
/// reach above the bottom bar.
class ClientApp extends StatefulWidget {
  const ClientApp({super.key});

  @override
  State<ClientApp> createState() => _ClientAppState();
}

class _ClientAppState extends State<ClientApp> {
  final _query = SearchQuery();
  final _searchFocus = FocusNode();
  _Tab _tab = _Tab.discover;

  @override
  void initState() {
    super.initState();
    addSampleOrders(GryffScope.read(context));
  }

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _go(_Tab tab) {
    if (tab != _Tab.search) _searchFocus.unfocus();
    setState(() => _tab = tab);
  }

  void _startSearch() {
    _go(_Tab.search);
    _searchFocus.requestFocus();
  }

  void _showCategory(String id) {
    _query
      ..clear()
      ..change(() => _query.category = id);
    _go(_Tab.search);
  }

  Future<void> _openOrder(Order order) async {
    final seeAll = await openOrder(context, order);
    if (seeAll && mounted) _go(_Tab.discover);
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final live = store.myLiveOrder ?? justArrived(store);
    // On the orders tab the running order is part of the list.
    final showLive = live != null && _tab != _Tab.orders;
    final showBasket =
        store.basketCount > 0 && (_tab == _Tab.discover || _tab == _Tab.search);
    final inset = (showLive ? 80.0 : 0.0) + (showBasket ? 76.0 : 0.0);
    return PopScope(
      // The back gesture leads to the first tab before it leaves the app.
      canPop: _tab == _Tab.discover,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(_Tab.discover);
      },
      child: _page(store, live, showLive, showBasket, inset),
    );
  }

  Widget _page(
    GryffStore store,
    Order? live,
    bool showLive,
    bool showBasket,
    double inset,
  ) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab.index,
              children: [
                DiscoverScreen(
                  onSearch: _startSearch,
                  onCategory: _showCategory,
                  bottomInset: inset,
                ),
                SearchScreen(
                  query: _query,
                  focus: _searchFocus,
                  bottomInset: inset,
                ),
                OrdersScreen(
                  onOpen: _openOrder,
                  onDiscover: () => _go(_Tab.discover),
                  bottomInset: inset,
                ),
                ProfileScreen(bottomInset: inset),
              ],
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Column(
              spacing: 8,
              children: [
                if (showLive) LiveCard(live!, onTap: () => _openOrder(live)),
                if (showBasket) const BasketBar(showRestaurant: true),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: GBottomBar(
        index: _tab.index,
        onChanged: (i) => _go(_Tab.values[i]),
        items: [
          GBarItem(
            context.tr('Discover', 'Entdecken'),
            Icons.explore_outlined,
            activeIcon: Icons.explore_rounded,
          ),
          GBarItem(context.tr('Search', 'Suche'), Icons.search_rounded),
          GBarItem(
            context.tr('Orders', 'Bestellungen'),
            Icons.receipt_long_outlined,
            activeIcon: Icons.receipt_long_rounded,
          ),
          GBarItem(
            context.tr('Profile', 'Profil'),
            Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
          ),
        ],
      ),
    );
  }
}
