import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import 'delivered_view.dart';
import 'ended_view.dart';
import 'live_map.dart';
import 'live_panel.dart';

/// One running order from "sent" to the thank-you.
class TrackingPage extends StatelessWidget {
  const TrackingPage({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final order = GryffScope.of(context).order(orderId);
    // Only after the demo was reset below an open page.
    if (order == null) return const Scaffold();
    return Scaffold(
      body: switch (order.phase) {
        OrderPhase.delivered || OrderPhase.pickedUp => DeliveredView(order),
        OrderPhase.declined || OrderPhase.cancelled => EndedView(order),
        _ => _Live(order),
      },
    );
  }
}

class _Live extends StatelessWidget {
  const _Live(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        // Stage, track and the next row peek out; the rest is one pull away.
        final wanted = 330 * media.textScaler.scale(1) + media.padding.bottom;
        final share = (wanted / box.maxHeight).clamp(0.3, 0.6);
        return Stack(
          children: [
            Positioned.fill(
              child: LiveMap(order: order, covered: box.maxHeight * share),
            ),
            DraggableScrollableSheet(
              initialChildSize: share,
              minChildSize: share * 0.6,
              maxChildSize: 0.92,
              snap: true,
              snapSizes: [share],
              builder: (context, scroll) => LivePanel(order, scroll: scroll),
            ),
            Positioned(
              left: 12,
              top: media.padding.top + 12,
              child: GIconButton(
                Icons.arrow_back_rounded,
                kind: GIconButtonKind.floating,
                label: context.tr('Back', 'Zurück'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        );
      },
    );
  }
}
