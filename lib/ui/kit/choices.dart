import '../../core/format.dart';
import '../theme.dart';
import 'material.dart';
import 'tap.dart';

/// One choice in a row of choices, or a filter that can be on or off.
/// 40 px high to the eye, 48 px to the finger.
class GChip extends StatelessWidget {
  const GChip(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
  }) : _filter = false;

  /// Shows a tick when it is on.
  const GChip.filter(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
  }) : _filter = true;

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final int? count;
  final bool _filter;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = onTap == null
        ? p.secondary
        : selected
        ? p.accent
        : p.text;
    final lead = _filter && selected ? Icons.check_rounded : icon;
    return GTap(
      onTap: onTap,
      selected: selected,
      focusRadius: BorderRadius.circular(GRadius.round),
      builder: (context, pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: pressedShade(selected ? p.accentSoft : p.surface, pressed),
              borderRadius: BorderRadius.circular(GRadius.round),
              border: Border.all(
                color: selected ? p.accent : p.line,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (lead != null) ...[
                  Icon(lead, size: 18, color: text),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GText.smallStrong.copyWith(color: text),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: GText.small.copyWith(
                      color: selected ? p.accent : p.secondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GSegment<T> {
  const GSegment(this.value, this.label, {this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Two to four choices next to each other, one is always on.
class GSegmented<T> extends StatelessWidget {
  const GSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<GSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = segments.length;
    final index = segments.indexWhere((s) => s.value == value);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.fill,
        borderRadius: GRadius.controlAll,
      ),
      child: Stack(
        children: [
          if (index >= 0)
            Positioned.fill(
              child: AnimatedAlign(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                alignment: Alignment(n == 1 ? 0 : -1 + 2 * index / (n - 1), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.text,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final (i, s) in segments.indexed)
                Expanded(
                  child: GTap(
                    onTap: () => onChanged(s.value),
                    selected: i == index,
                    inGroup: true,
                    focusRadius: BorderRadius.circular(12),
                    builder: (context, pressed) {
                      final color = i == index ? p.background : p.text;
                      return Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (s.icon != null) ...[
                                Icon(s.icon, size: 18, color: color),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                s.label,
                                maxLines: 1,
                                style: GText.smallStrong.copyWith(color: color),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Minus, number, plus. With [onRemove] the minus turns into a bin at [min].
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 99,
    this.onRemove,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final atMin = value <= min;
    return Container(
      decoration: BoxDecoration(
        color: p.fill,
        borderRadius: BorderRadius.circular(GRadius.round),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: atMin && onRemove != null
                ? Icons.delete_outline_rounded
                : Icons.remove_rounded,
            label: atMin && onRemove != null
                ? context.tr('Remove', 'Entfernen')
                : context.tr('One less', 'Eins weniger'),
            onTap: atMin ? onRemove : () => onChanged(value - 1),
          ),
          Semantics(
            liveRegion: true,
            label: context.tr('Quantity $value', 'Menge $value'),
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 28),
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: GText.number.copyWith(
                  color: p.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            label: context.tr('One more', 'Eins mehr'),
            onTap: value >= max ? null : () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GTap(
      onTap: onTap,
      label: label,
      focusRadius: BorderRadius.circular(GRadius.round),
      builder: (context, pressed) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pressed ? pressedShade(p.fill, true) : null,
        ),
        child: Icon(
          icon,
          size: 22,
          color: onTap == null ? p.secondary.withValues(alpha: 0.5) : p.text,
        ),
      ),
    );
  }
}
