import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../widgets/note_box.dart';
import '../words.dart';
import 'dispatch_row.dart';
import 'way_map.dart';

/// "Who delivers?": one tap picks somebody of the own team or a partner
/// company, the button below asks them. Nobody is picked in advance.
Future<void> showDispatch(BuildContext context, Order order) {
  final picked = ValueNotifier<String?>(null);
  return showGSheet<void>(
    context,
    title: context.tr('Who delivers?', 'Wer liefert?'),
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    builder: (context) => _Choices(order: order, picked: picked),
    footer: (context) => ValueListenableBuilder(
      valueListenable: picked,
      builder: (context, id, _) => _AskButton(order: order, id: id),
    ),
  );
}

/// Somebody can be asked elsewhere while the sheet is open. A sheet that is closing keeps its looks.
bool _settled(BuildContext context, Order order) => ModalRoute.of(context)!.isCurrent && !order.needsCourier;

class _Choices extends StatelessWidget {
  const _Choices({required this.order, required this.picked});

  final Order order;
  final ValueNotifier<String?> picked;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    if (_settled(context, order)) {
      final who = whoDelivers(context, store, order);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          context.tr(
            '$who has been asked for this order already.',
            '$who ist für diese Bestellung schon angefragt.',
          ),
          style: GText.subheading,
        ),
      );
    }
    final options = store.dispatchOptions(order);
    final inside = store.restaurant(order.restaurantId).carFreeZone;
    final team = options.where((o) => o.courier != null).toList();
    final partners = options.where((o) => o.partner != null).toList();
    final free = options.where((o) => o.hurdle == null).toList();
    final byTime = [...free]..sort((a, b) => a.eta.compareTo(b.eta));
    final quickest = byTime.firstOrNull?.id;
    final prices = {for (final o in free) o.price}.toList()..sort();

    return ValueListenableBuilder(
      valueListenable: picked,
      builder: (context, id, _) {
        Widget row(DispatchOption option) => DispatchRow(
          option: option,
          selected: option.id == id && option.hurdle == null,
          quickest: free.length > 1 && option.id == quickest,
          // Says nothing when everybody costs the same.
          cheapest: option.hurdle == null && prices.length > 1 && option.price == prices.first,
          favourite: store.favouritePartners.contains(option.id),
          onTap: option.hurdle == null ? () => picked.value = option.id : null,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Beat(
                builder: (context, now) => Text(
                  '${streetOf(order.place)}, ${distanceOf(order)}. ${_food(context, now)}',
                  style: GText.body.secondary(context),
                ),
              ),
            ),
            ClipRRect(
              borderRadius: GRadius.cardAll,
              child: SizedBox(
                height: 120,
                child: WayMap(
                  order,
                  pinSize: 34,
                  fitPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 22),
                ),
              ),
            ),
            if (free.isEmpty) ...[
              const SizedBox(height: 12),
              NoteBox(
                context.tr(
                  'Nobody can come right now. Try again in a few minutes, the list updates by itself.',
                  'Gerade kann niemand kommen. Versuch es in ein paar Minuten nochmals, die Liste erneuert sich selbst.',
                ),
                tone: GTone.waiting,
              ),
            ],
            LayoutBuilder(
              builder: (context, box) {
                final groups = [_team(context, team, row), _companies(context, partners, row)];
                if (box.maxWidth < 560) return Column(children: groups);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [for (final g in groups) Expanded(child: g)],
                );
              },
            ),
            if (options.any((o) => o.hurdle == Hurdle.carFreeZone)) ...[
              const SizedBox(height: 8),
              NoteBox(
                context.tr(
                  '${inside ? 'You are' : 'The customer is'} in the car-free inner city. Cars and scooters may only drive there from Monday to Saturday, 5 to 11 am. Choose a bike.',
                  '${inside ? 'Du bist' : 'Der Gast ist'} in der autofreien Innenstadt. Autos und Roller dürfen dort nur Montag bis Samstag von 5 bis 11 Uhr fahren. Wähle ein Velo.',
                ),
                icon: Icons.pedal_bike_rounded,
                tone: GTone.info,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _team(BuildContext context, List<DispatchOption> team, Widget Function(DispatchOption) row) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GroupTitle(context.tr('Your team', 'Dein Team'), context.tr('No extra cost', 'Ohne Mehrkosten')),
          if (team.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(
                context.tr(
                  'Nobody on your team yet. Add people under Couriers.',
                  'Noch niemand im Team. Füge Leute unter Kuriere hinzu.',
                ),
                style: GText.body.secondary(context),
              ),
            ),
          for (final o in team) row(o),
        ],
      );

  Widget _companies(
    BuildContext context,
    List<DispatchOption> partners,
    Widget Function(DispatchOption) row,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _GroupTitle(context.tr('Delivery partners', 'Lieferpartner'), context.tr('Fixed price', 'Fixpreis')),
      for (final o in partners) row(o),
    ],
  );

  String _food(BuildContext context, DateTime now) {
    if (order.kitchen == KitchenState.ready) return context.tr('The food is ready.', 'Das Essen ist fertig.');
    final left = tight(minutesLabel(context, order.cookLeftAt(now)));
    return context.tr('Food ready in $left', 'Essen fertig in $left');
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title, this.note);

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(title, style: GText.subheading)),
        ),
        Text(note, style: GText.small.secondary(context)),
      ],
    ),
  );
}

class _AskButton extends StatelessWidget {
  const _AskButton({required this.order, required this.id});

  final Order order;
  final String? id;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    if (_settled(context, order)) {
      return GButton(
        context.tr('Close', 'Schliessen'),
        kind: GButtonKind.soft,
        onPressed: () => Navigator.of(context).pop(),
      );
    }
    final option = store.dispatchOptions(order).where((o) => o.id == id && o.hurdle == null).firstOrNull;
    if (option == null) {
      return GButton(context.tr('Choose who delivers', 'Wähle, wer liefert'), onPressed: null);
    }
    final name = option.name;
    return GButton(
      option.partner == null
          ? context.tr('Ask $name', '$name anfragen')
          : context.tr('Request delivery from $name', 'Lieferung bei $name anfragen'),
      trailing: option.partner == null ? null : chf(option.price),
      onPressed: () {
        final partner = option.partner;
        final sent = partner == null ? store.offer(order, option.courier!) : store.request(order, partner);
        if (sent) {
          Navigator.of(context).pop();
        } else {
          GToast.show(
            context,
            context.tr(
              '$name is no longer available. Choose someone else.',
              '$name ist nicht mehr verfügbar. Wähle jemand anderen.',
            ),
            icon: Icons.info_outline_rounded,
          );
        }
      },
    );
  }
}
