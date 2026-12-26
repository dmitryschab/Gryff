import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import 'settings/settings_page.dart';
import 'words.dart';

/// Whose counter this is, with the way to the settings.
class RestaurantHeader extends StatelessWidget {
  const RestaurantHeader({super.key, required this.wide});

  /// On a tablet the open switch and the busy setting fit into the same line.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(store.operatorRestaurantId);
    final name = GTap(
      onTap: () => _switchRestaurant(context),
      label: context.tr('${r.name}, change restaurant', '${r.name}, Restaurant wechseln'),
      builder: (context, pressed) => Opacity(
        opacity: pressed ? 0.6 : 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(r.name, style: GText.title),
                ),
              ),
              const Icon(Icons.expand_more_rounded, size: 28),
            ],
          ),
        ),
      ),
    );
    return ColoredBox(
      color: GColors.paper,
      child: SafeArea(
        bottom: false,
        left: !wide,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: name),
              ),
              if (wide) ...[const ServiceControls(), const SizedBox(width: 12)],
              GIconButton(
                Icons.settings_outlined,
                label: context.tr('Settings', 'Einstellungen'),
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _setBusy(BuildContext context, String id, int minutes) {
  final store = GryffScope.read(context);
  if ((store.busyMinutes[id] ?? 0) == minutes) return;
  store.setBusy(id, minutes);
  GToast.show(
    context,
    minutes == 0
        ? context.tr('Customers see your usual time again.', 'Gäste sehen wieder deine übliche Zeit.')
        : context.tr(
            'Busy: customers now see $minutes minutes more.',
            'Viel los: Gäste sehen jetzt $minutes Minuten mehr.',
          ),
    icon: Icons.schedule_rounded,
  );
}

/// Open or closed, and how much longer the kitchen needs right now.
class ServiceControls extends StatelessWidget {
  const ServiceControls({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final id = store.operatorRestaurantId;
    final open = store.isOpen(id);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GSwitch(
          value: open,
          label: context.tr('Accept orders', 'Bestellungen annehmen'),
          onChanged: (value) => GryffScope.read(context).setOpen(id, value),
        ),
        const SizedBox(width: 10),
        ExcludeSemantics(
          child: Text(
            open ? context.tr('Open', 'Offen') : context.tr('Closed', 'Zu'),
            style: GText.bodyStrong.tint(open ? GColors.leafDeep : GColors.brickDeep),
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Semantics(
              label: context.tr('Extra time when it is busy', 'Mehr Zeit, wenn viel los ist'),
              container: true,
              explicitChildNodes: true,
              child: GSegmented<int>(
                value: store.busyMinutes[id] ?? 0,
                onChanged: (value) => _setBusy(context, id, value),
                segments: [
                  const GSegment(0, 'Normal'),
                  for (final m in const [10, 20]) GSegment(m, context.tr('+$m min', '+$m Min.')),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _switchRestaurant(BuildContext context) => showGSheet<void>(
  context,
  title: context.tr('Your restaurants', 'Deine Restaurants'),
  padding: const EdgeInsets.only(bottom: 12),
  builder: (context) {
    final store = GryffScope.of(context);
    return Column(
      children: [
        for (final r in store.restaurants)
          GRow(
            lead: _Badge(r),
            title: r.name,
            subtitle: r.district,
            trailing: r.id == store.operatorRestaurantId
                ? const Icon(Icons.check_rounded, color: GColors.cobalt)
                : _openCount(context, store, r),
            onTap: () {
              Navigator.of(context).pop();
              GryffScope.read(context).operate(r.id);
            },
          ),
      ],
    );
  },
);

Widget _openCount(BuildContext context, GryffStore store, Restaurant r) {
  final n = store.ordersOf(r.id).where((o) => Stage.of(o) == Stage.fresh).length;
  if (n > 0) return StatusTag(context.tr('$n new', '$n neu'), tone: GTone.waiting);
  return store.isOpen(r.id) ? const SizedBox.shrink() : StatusTag(context.tr('Closed', 'Zu'));
}

class _Badge extends StatelessWidget {
  const _Badge(this.restaurant);

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 52,
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(color: restaurant.color, borderRadius: GRadius.controlAll),
    child: PlateImage(restaurant.heroPlates.firstOrNull, size: 42),
  );
}
