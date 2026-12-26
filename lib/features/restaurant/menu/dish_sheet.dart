import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../words.dart';
import 'facts_sheet.dart';

/// One dish for the operator: price, sold out, allergens and origin.
Future<void> showDish(BuildContext context, Dish dish) => showGSheet<void>(
  context,
  padding: const EdgeInsets.only(bottom: 16),
  builder: (_) => _DishSheet(dish.restaurantId, dish.id),
);

class _DishSheet extends StatefulWidget {
  const _DishSheet(this.restaurantId, this.dishId);

  final String restaurantId;
  final String dishId;

  @override
  State<_DishSheet> createState() => _DishSheetState();
}

class _DishSheetState extends State<_DishSheet> {
  late final _price = TextEditingController();
  double? _shown;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  double? get _typed {
    final value = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    return value == null || value <= 0 || value > 999 ? null : (value * 20).round() / 20;
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final r = store.restaurant(widget.restaurantId);
    final dish = r.dishes.firstWhere((d) => d.id == widget.dishId);
    final price = store.priceOf(dish);
    if (_shown != price) {
      _shown = price;
      _price.text = price.toStringAsFixed(2);
    }
    final gone = store.soldOut.contains(dish.id);
    final typed = _typed;
    const pad = EdgeInsets.symmetric(horizontal: 20);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dish.image != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: PlateStage(color: r.color, plates: [dish.image], layout: PlateLayout.hero, height: 210),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: FitWords(child: Text(dish.name.of(context), style: GText.title)),
        ),
        if (dish.desc.of(context).isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(dish.desc.of(context), style: GText.body.secondary(context)),
          ),
        const SizedBox(height: 18),
        Padding(
          padding: pad,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: GField(
                  label: context.tr('Price in CHF', 'Preis in CHF'),
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              GButton(
                context.tr('Save', 'Speichern'),
                expand: false,
                onPressed: typed == null || typed == price ? null : () => _save(dish, typed),
              ),
            ],
          ),
        ),
        if (typed == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              context.tr('Enter a price such as 18.50.', 'Gib einen Preis ein, zum Beispiel 18.50.'),
              style: GText.small.tint(GColors.brickDeep),
            ),
          ),
        const SizedBox(height: 10),
        GSwitchRow(
          title: context.tr('Available', 'Verfügbar'),
          subtitle: gone
              ? context.tr('Customers see it as sold out', 'Gäste sehen es als ausverkauft')
              : context.tr('Customers can order it', 'Gäste können es bestellen'),
          value: !gone,
          onChanged: (value) => store.setSoldOut(dish.id, !value),
        ),
        const Padding(padding: pad, child: Divider(height: 24)),
        Padding(padding: pad, child: DishFacts(dish)),
        const SizedBox(height: 14),
        Padding(
          padding: pad,
          child: GButton(
            needsFacts(dish)
                ? context.tr('Enter allergens and origin', 'Allergene und Herkunft eintragen')
                : context.tr('Change these details', 'Angaben ändern'),
            kind: needsFacts(dish) ? GButtonKind.dark : GButtonKind.soft,
            onPressed: () => showFacts(context, dish),
          ),
        ),
      ],
    );
  }

  void _save(Dish dish, double price) {
    FocusScope.of(context).unfocus();
    GryffScope.read(context).setPrice(dish, price);
    GToast.show(
      context,
      context.tr('New price: ${chf(price)}', 'Neuer Preis: ${chf(price)}'),
      icon: Icons.check_rounded,
      bottom: 24,
    );
  }
}

/// Allergens and origin in words, or that they are missing.
class DishFacts extends StatelessWidget {
  const DishFacts(this.dish, {super.key, this.forCustomer = false});

  final Dish dish;
  final bool forCustomer;

  @override
  Widget build(BuildContext context) {
    final allergens = dish.allergens;
    final missing = forCustomer
        ? context.tr('Not confirmed by the restaurant yet', 'Vom Restaurant noch nicht bestätigt')
        : context.tr('Not confirmed yet', 'Noch nicht bestätigt');
    final fishy = needsFacts(dish);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fact(
          context,
          context.tr('Allergens', 'Allergene'),
          allergens == null
              ? missing
              : allergens.isEmpty
              ? context.tr('None', 'Keine')
              : [for (final a in allergens) allergenNames[a]?.of(context) ?? a].join(', '),
        ),
        const SizedBox(height: 10),
        _fact(
          context,
          context.tr('Origin of meat and fish', 'Herkunft von Fleisch und Fisch'),
          dish.origin?.of(context) ??
              (fishy ? missing : context.tr('No meat or fish', 'Kein Fleisch, kein Fisch')),
        ),
      ],
    );
  }

  Widget _fact(BuildContext context, String title, String text) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: GText.smallStrong),
      const SizedBox(height: 2),
      Text(text, style: GText.body.secondary(context)),
    ],
  );
}
