import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../words.dart';

/// The operator states allergens and origin. Until then customers read that
/// the restaurant has not confirmed them.
Future<void> showFacts(BuildContext context, Dish dish) =>
    showGSheet<void>(context, title: dish.name.of(context), builder: (_) => _FactsForm(dish));

class _FactsForm extends StatefulWidget {
  const _FactsForm(this.dish);

  final Dish dish;

  @override
  State<_FactsForm> createState() => _FactsFormState();
}

class _FactsFormState extends State<_FactsForm> {
  late final Set<String> _picked = {...?widget.dish.allergens};
  late bool _none = widget.dish.allergens?.isEmpty ?? false;
  late bool _noMeat = widget.dish.origin == null && !needsFacts(widget.dish);
  final _origin = TextEditingController();
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    _origin.text = widget.dish.origin?.of(context) ?? '';
  }

  @override
  void dispose() {
    _origin.dispose();
    super.dispose();
  }

  bool get _hasFish => _picked.any(const {'fish', 'crustaceans', 'molluscs'}.contains);
  bool get _ready =>
      (_none || _picked.isNotEmpty) && ((_noMeat && !_hasFish) || _origin.text.trim().isNotEmpty);

  void _confirm() {
    final origin = _origin.text.trim();
    GryffScope.read(context).stateFacts(
      widget.dish,
      allergens: [
        for (final a in allergenNames.keys)
          if (_picked.contains(a)) a,
      ],
      origin: origin.isEmpty || (_noMeat && !_hasFish) ? null : Txt(origin, origin),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.tr('Customers read this before they order.', 'Gäste lesen das, bevor sie bestellen.'),
        style: GText.body.secondary(context),
      ),
      const SizedBox(height: 18),
      Text(context.tr('Contains', 'Enthält'), style: GText.subheading),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final MapEntry(key: code, value: name) in allergenNames.entries)
            GChip.filter(
              name.of(context),
              selected: _picked.contains(code),
              onTap: () => setState(() {
                _none = false;
                if (!_picked.remove(code)) _picked.add(code);
              }),
            ),
          GChip.filter(
            context.tr('None of these', 'Nichts davon'),
            selected: _none,
            onTap: () => setState(() {
              _none = !_none;
              if (_none) _picked.clear();
            }),
          ),
        ],
      ),
      const SizedBox(height: 18),
      GField(
        label: context.tr('Origin of meat and fish', 'Herkunft von Fleisch und Fisch'),
        hint: context.tr('Salmon: Norway', 'Lachs: Norwegen'),
        controller: _origin,
        enabled: !_noMeat || _hasFish,
        onChanged: (_) => setState(() {}),
      ),
      GCheckRow(
        padding: const EdgeInsets.symmetric(vertical: 10),
        title: context.tr('No meat or fish in it', 'Kein Fleisch und kein Fisch drin'),
        value: _noMeat && !_hasFish,
        onChanged: _hasFish ? null : (value) => setState(() => _noMeat = value),
      ),
      const SizedBox(height: 14),
      GButton(context.tr('Confirm', 'Bestätigen'), onPressed: _ready ? _confirm : null),
    ],
  );
}
