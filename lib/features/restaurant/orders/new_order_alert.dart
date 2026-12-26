import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../words.dart';
import 'order_items.dart';

/// Fills the screen with the colour of the restaurant when a new order comes
/// in while the operator looks at another tab.
Future<void> showNewOrderAlert(BuildContext context, Order order, {required VoidCallback onShow}) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 160),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        pageBuilder: (_, _, _) => _NewOrderAlert(order: order, onShow: onShow),
      ),
    );

class _NewOrderAlert extends StatelessWidget {
  const _NewOrderAlert({required this.order, required this.onShow});

  final Order order;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final color = store.restaurant(order.restaurantId).color;
    if (Stage.of(order) != Stage.fresh) _leave(context);
    final plates = order.lines.map((l) => l.dish.image).nonNulls.toList();
    final size = MediaQuery.sizeOf(context);
    final big = (size.shortestSide * 0.92).clamp(0.0, 620.0);
    return Scaffold(
      backgroundColor: color,
      body: Stack(
        children: [
          Positioned(
            right: -big * 0.3,
            bottom: size.height * 0.16,
            child: PlateImage(plates.firstOrNull, size: big),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: FitWords(
                          child: Text(
                            context.tr('New order', 'Neue Bestellung'),
                            style: GText.bigNumber.onPlate,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('${shortName(order.customer)}, ${chf(order.total)}', style: GText.heading.onPlate),
                      const SizedBox(height: 24),
                      Expanded(
                        child: SingleChildScrollView(
                          child: DefaultTextStyle.merge(
                            style: const TextStyle(color: GColors.ink),
                            child: OrderItems(order, large: true, limit: 4),
                          ),
                        ),
                      ),
                      GButton(context.tr('Show order', 'Bestellung zeigen'), onPressed: onShow),
                      const SizedBox(height: 4),
                      Center(
                        child: GTap(
                          onTap: () => Navigator.of(context).pop(),
                          builder: (context, pressed) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                            child: Text(
                              context.tr('Later', 'Später'),
                              style: GText.bodyStrong.tint(GColors.ink.withValues(alpha: pressed ? 0.6 : 1)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The order was cancelled or accepted meanwhile.
  void _leave(BuildContext context) {
    final route = ModalRoute.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route != null && route.isActive) route.navigator?.removeRoute(route);
    });
  }
}
