import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import 'couriers/couriers_screen.dart';
import 'menu/menu_screen.dart';
import 'numbers/numbers_screen.dart';
import 'orders/new_order_alert.dart';
import 'orders/orders_screen.dart';
import 'restaurant_header.dart';
import 'widgets/side_rail.dart';
import 'words.dart';

/// From this width on the screens use columns and a rail.
const tabletWidth = 840.0;

/// The restaurant operator behind the counter.
class RestaurantApp extends StatefulWidget {
  const RestaurantApp({super.key});

  @override
  State<RestaurantApp> createState() => _RestaurantAppState();
}

class _RestaurantAppState extends State<RestaurantApp> {
  int _tab = 0;
  final Set<String> _seen = {};
  String? _restaurantId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _announce(GryffScope.of(context));
  }

  /// Makes sure that nobody misses a new order while looking at something else.
  void _announce(GryffStore store) {
    if (store.role != AppRole.restaurant) return;
    final sameBoard = _restaurantId == store.operatorRestaurantId;
    final opening = _restaurantId == null;
    _restaurantId = store.operatorRestaurantId;
    final fresh = store
        .ordersOf(store.operatorRestaurantId)
        .where((o) => Stage.of(o) == Stage.fresh && _seen.add(o.id))
        // The orders that fill the board of another restaurant are no news.
        .where((o) => sameBoard || o.mine)
        .toList();
    if (fresh.isEmpty || opening) return;
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _show(fresh.last);
    });
  }

  void _show(Order order) {
    final covered = !(ModalRoute.of(context)?.isCurrent ?? true);
    if (covered || (_tab == 0 && _scrolledAway)) {
      // Somebody is choosing a courier, typing or reading further down the
      // board: say it, but do not get in the way.
      GToast.show(
        context,
        context.tr(
          'New order from ${shortName(order.customer)}',
          'Neue Bestellung von ${shortName(order.customer)}',
        ),
        icon: Icons.notifications_active_rounded,
        actionLabel: context.tr('Show', 'Zeigen'),
        onAction: _openOrders,
        duration: const Duration(seconds: 6),
      );
    } else if (_tab != 0) {
      showNewOrderAlert(context, order, onShow: _openOrders);
    }
  }

  void _openOrders() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    // New orders are at the top.
    if (_tab == 0 && _scrolledAway) _board!.jumpTo(0);
    setState(() => _tab = 0);
  }

  /// The list on screen. A tablet has several, and there new orders stay in sight.
  ScrollController? get _board => PrimaryScrollController.maybeOf(context);

  bool get _scrolledAway => _board?.positions.length == 1 && _board!.offset > 200;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final waiting = store.waitingFor(AppRole.restaurant);
    final items = [
      GBarItem(
        context.tr('Orders', 'Bestellungen'),
        Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        badge: waiting,
      ),
      GBarItem(
        context.tr('Couriers', 'Kuriere'),
        Icons.pedal_bike_outlined,
        activeIcon: Icons.pedal_bike_rounded,
      ),
      GBarItem(
        context.tr('Menu', 'Speisekarte'),
        Icons.restaurant_menu_outlined,
        activeIcon: Icons.restaurant_menu_rounded,
      ),
      GBarItem(
        context.tr('Numbers', 'Zahlen'),
        Icons.bar_chart_outlined,
        activeIcon: Icons.bar_chart_rounded,
      ),
    ];
    final wide = MediaQuery.sizeOf(context).width >= tabletWidth;
    void go(int i) => setState(() => _tab = i);
    final page = KeyedSubtree(
      // Every restaurant starts with fresh lists and filters.
      key: ValueKey((store.operatorRestaurantId, _tab)),
      child: switch (_tab) {
        0 => const OrdersScreen(),
        1 => const CouriersScreen(),
        2 => const MenuScreen(),
        _ => const NumbersScreen(),
      },
    );
    return Scaffold(
      backgroundColor: GColors.mist,
      resizeToAvoidBottomInset: true,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide) SideRail(items: items, index: _tab, onChanged: go),
          Expanded(
            child: Column(
              children: [
                RestaurantHeader(wide: wide),
                Expanded(child: page),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide ? null : GBottomBar(items: items, index: _tab, onChanged: go),
    );
  }
}
