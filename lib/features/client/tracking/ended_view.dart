import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import '../common/nav.dart';
import '../discover/picks.dart';
import 'order_story.dart';

/// Declined or cancelled: why, that it costs nothing, and a way on.
class EndedView extends StatelessWidget {
  const EndedView(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(order.restaurantId);
    final declined = order.phase == OrderPhase.declined;
    final story = OrderStory.of(context, store, order);
    // Something similar, or simply whoever is quick.
    final other = quickest(store).where((o) => o.id != r.id).toList()
      ..sort((a, b) => _alike(b, r).compareTo(_alike(a, r)));
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: GIconButton(
              Icons.close_rounded,
              label: context.tr('Close', 'Schliessen'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: GSpace.page,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const EmptyPlate(
                      size: 148,
                      child: Icon(
                        Icons.close_rounded,
                        size: 48,
                        color: GColors.slate,
                      ),
                    ),
                    const SizedBox(height: GSpace.xl),
                    FitWords(child: Text(story.title, style: GText.display)),
                    if (story.detail.isNotEmpty) ...[
                      const SizedBox(height: GSpace.m),
                      Text(story.detail, style: GText.subheading),
                    ],
                    const SizedBox(height: GSpace.s),
                    Text(
                      order.pay == PayWith.cash
                          ? context.tr(
                              'You pay nothing.',
                              'Du bezahlst nichts.',
                            )
                          : context.tr(
                              'You pay nothing. ${amount(order.total)} goes back to you with ${order.pay.label(context)}.',
                              'Du bezahlst nichts. ${amount(order.total)} gehen mit ${order.pay.label(context)} an dich zurück.',
                            ),
                      style: GText.body.secondary(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              children: [
                if (declined && other.isNotEmpty)
                  GButton(
                    context.tr(
                      'Try ${other.first.name}',
                      'Zu ${other.first.name}',
                    ),
                    onPressed: () => openRestaurant(context, other.first),
                  )
                else
                  GButton(
                    context.tr('Order it again', 'Nochmals bestellen'),
                    onPressed: () => orderAgain(context, order),
                  ),
                GTextAction(
                  context.tr('See all restaurants', 'Alle Restaurants zeigen'),
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static int _alike(Restaurant a, Restaurant b) =>
      a.categories.where(b.categories.contains).length;
}
