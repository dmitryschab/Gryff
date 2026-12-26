import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';

/// One group of options with its rule in words.
class OptionPart extends StatelessWidget {
  const OptionPart({
    super.key,
    required this.group,
    required this.picked,
    required this.remind,
    required this.onChanged,
  });

  final OptionGroup group;

  /// Changed in place.
  final Set<Choice> picked;

  /// The customer tried to go on without it.
  final bool remind;
  final VoidCallback onChanged;

  String _rule(BuildContext context) {
    final OptionGroup(:min, :max) = group;
    if (max == 1) {
      return min == 1
          ? context.tr('Choose one', 'Wähle eins')
          : context.tr('One, if you like', 'Eins, wenn du magst');
    }
    if (min == 0) return context.tr('Up to $max', 'Bis zu $max');
    return context.tr('Choose $min to $max', 'Wähle $min bis $max');
  }

  @override
  Widget build(BuildContext context) {
    final full = picked.length >= group.max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(group.name.of(context), style: GText.heading),
              ),
              const SizedBox(height: 2),
              Text(
                _rule(context),
                style: remind
                    ? GText.smallStrong.tint(context.palette.bad)
                    : GText.small.secondary(context),
              ),
            ],
          ),
        ),
        for (final c in group.choices)
          if (group.single)
            GRadioRow(
              title: c.name.of(context),
              price: c.price,
              selected: picked.contains(c),
              onTap: () {
                final again = picked.contains(c);
                picked.clear();
                // An optional choice goes away with a second tap.
                if (!again || group.required) picked.add(c);
                onChanged();
              },
            )
          else
            GCheckRow(
              title: c.name.of(context),
              price: c.price,
              value: picked.contains(c),
              onChanged: full && !picked.contains(c)
                  ? null
                  : (on) {
                      on ? picked.add(c) : picked.remove(c);
                      onChanged();
                    },
            ),
      ],
    );
  }
}
