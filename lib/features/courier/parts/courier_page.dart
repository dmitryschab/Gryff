import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';

/// Back to the map, for whatever is open and belongs to somebody or something else by now.
void closePages(BuildContext context) => WidgetsBinding.instance.addPostFrameCallback((_) {
  if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
});

/// A page above the map: a way back, a title, content. An offer that comes in
/// meanwhile shows up at the lower edge.
class CourierPage extends StatelessWidget {
  const CourierPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: GIconButton(
                      Icons.arrow_back_rounded,
                      label: context.tr('Back', 'Zurück'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                        child: Semantics(
                          header: true,
                          child: FitWords(child: Text(title, style: GText.display)),
                        ),
                      ),
                      ...children,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const _OfferPeek(),
    );
  }
}

class _OfferPeek extends StatelessWidget {
  const _OfferPeek();

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final order = store.dispatcherFor == null ? store.jobOf(store.me) : null;
    if (order == null || order.courierState != CourierState.offered) return const SizedBox.shrink();
    return MapPanel(
      padding: const EdgeInsets.all(GSpace.l),
      child: Row(
        children: [
          CountdownRing(
            key: ValueKey(order.offerUntil),
            deadline: order.offerUntil!,
            total: GryffStore.offerTime,
            size: 56,
          ),
          const SizedBox(width: GSpace.l),
          Expanded(
            child: GButton(
              context.tr('Look at the offer', 'Anfrage ansehen'),
              size: GButtonSize.large,
              onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
            ),
          ),
        ],
      ),
    );
  }
}
