import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import 'food_facts.dart';
import 'option_part.dart';

/// What the customer chose, and where the plate was on the screen.
class DishPick {
  const DishPick(this.line, this.from);

  final Line line;
  final Rect? from;
}

Future<DishPick?> showDishSheet(BuildContext context, Dish dish) =>
    showModalBottomSheet<DishPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C000000),
      builder: (_) => _DishSheet(dish),
    );

class _DishSheet extends StatefulWidget {
  const _DishSheet(this.dish);

  final Dish dish;

  @override
  State<_DishSheet> createState() => _DishSheetState();
}

class _DishSheetState extends State<_DishSheet> {
  final _plate = GlobalKey();
  late final _groups = {for (final g in widget.dish.options) g: GlobalKey()};
  late final _picks = {for (final g in widget.dish.options) g: <Choice>{}};
  int _quantity = 1;
  String _note = '';

  /// Set after a tap on the button with something missing.
  bool _reminded = false;

  Iterable<OptionGroup> get _missing =>
      _picks.keys.where((g) => _picks[g]!.length < g.min);

  /// In the order of the menu, so that equal dishes share one line.
  List<Choice> get _chosen => [
    for (final MapEntry(key: g, value: picked) in _picks.entries)
      for (final c in g.choices)
        if (picked.contains(c)) c,
  ];

  void _submit(double unitPrice) {
    final missing = _missing.firstOrNull;
    if (missing != null) {
      setState(() => _reminded = true);
      Scrollable.ensureVisible(
        _groups[missing]!.currentContext!,
        alignment: 0.1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    final plate = _plate.currentContext;
    Navigator.of(context).pop(
      DishPick(
        Line(
          dish: widget.dish,
          unitPrice: unitPrice,
          picks: _chosen,
          quantity: _quantity,
          note: _note.trim(),
        ),
        plate == null ? null : globalRectOf(plate),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final store = GryffScope.of(context);
    final dish = widget.dish;
    final r = store.restaurant(dish.restaurantId);
    final unitPrice =
        store.priceOf(dish) +
        _chosen.fold<double>(0, (sum, c) => sum + c.price);
    final keyboard = media.viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
        child: ClipRRect(
          borderRadius: GRadius.sheetTop,
          child: Material(
            color: context.palette.surface,
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _stage(r),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                              child: _words(context, store),
                            ),
                            for (final g in dish.options)
                              OptionPart(
                                key: _groups[g],
                                group: g,
                                picked: _picks[g]!,
                                remind: _reminded && _picks[g]!.length < g.min,
                                onChanged: () => setState(() {}),
                              ),
                            // Nothing to say to the kitchen about a bottle.
                            if (isDrink(r, dish))
                              const SizedBox(height: GSpace.s)
                            else
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: GField(
                                  label: context.tr(
                                    'Note to the kitchen',
                                    'Bemerkung an die Küche',
                                  ),
                                  hint: context.tr(
                                    'For example no onions',
                                    'Zum Beispiel ohne Zwiebeln',
                                  ),
                                  maxLines: 3,
                                  maxLength: 140,
                                  onChanged: (value) => _note = value,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        12,
                        20,
                        16 + (keyboard > 0 ? 0 : media.viewPadding.bottom),
                      ),
                      child: _footer(context, store, unitPrice),
                    ),
                  ],
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: GIconButton(
                    Icons.close_rounded,
                    kind: GIconButtonKind.floating,
                    label: context.tr('Close', 'Schliessen'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The plate stands on the colour and runs over its edges. Without a
  /// picture only a strip of the colour is left.
  Widget _stage(Restaurant r) {
    final image = widget.dish.image;
    if (image == null) return Container(height: 72, color: r.color);
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxWidth * 0.94).clamp(0.0, 420.0);
        return ClipRect(
          child: Container(
            height: size * 0.84,
            width: double.infinity,
            color: r.color,
            child: OverflowBox(
              minWidth: 0,
              maxWidth: size,
              maxHeight: size,
              minHeight: size,
              alignment: const Alignment(0, -1),
              child: PlateImage(
                image,
                key: _plate,
                size: size,
                label: widget.dish.name.of(context),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _words(BuildContext context, GryffStore store) {
    final dish = widget.dish;
    final p = context.palette;
    final tags = shownTags(dish);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: FitWords(
            child: Text(dish.name.of(context), style: GText.title),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          chf(store.priceOf(dish)),
          style: GText.number.copyWith(fontSize: 17),
        ),
        const SizedBox(height: GSpace.s),
        Text(dish.desc.of(context), style: GText.body.secondary(context)),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: GSpace.s),
          Wrap(
            spacing: 14,
            children: [
              for (final tag in tags)
                InfoBit(
                  tagIcon(tag),
                  tagLabel(context, tag),
                  color: tag == 'spicy' ? p.bad : p.good,
                ),
            ],
          ),
        ],
        const SizedBox(height: GSpace.l),
        if (dish.alcohol > 0) ...[
          AgeNote(dish.alcohol, pickup: store.draft.pickup),
          const SizedBox(height: GSpace.m),
        ],
        FoodFacts(dish),
      ],
    );
  }

  Widget _footer(BuildContext context, GryffStore store, double unitPrice) {
    final dish = widget.dish;
    if (!store.isOpen(dish.restaurantId)) {
      return GButton(
        context.tr('Closed right now', 'Gerade geschlossen'),
        onPressed: null,
      );
    }
    if (store.soldOut.contains(dish.id)) {
      return GButton(
        context.tr('Sold out today', 'Heute ausverkauft'),
        onPressed: null,
      );
    }
    final sum = amount(unitPrice * _quantity);
    final missing = _missing.firstOrNull;
    final button = GButton(
      missing == null
          ? context.tr('Add for $sum', 'Hinzufügen für $sum')
          : context.tr(
              'Choose: ${missing.name.of(context)}',
              '${missing.name.of(context)} wählen',
            ),
      kind: missing == null ? GButtonKind.primary : GButtonKind.dark,
      onPressed: () => _submit(unitPrice),
    );
    final stepper = QuantityStepper(
      value: _quantity,
      max: 20,
      onChanged: (value) => setState(() => _quantity = value),
    );
    // With very large text the price would not fit next to the number.
    if (MediaQuery.textScalerOf(context).scale(1) > 1.35) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: GSpace.s,
        children: [stepper, button],
      );
    }
    return Row(
      children: [
        stepper,
        const SizedBox(width: GSpace.m),
        Expanded(child: button),
      ],
    );
  }
}
