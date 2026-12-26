import '../../core/format.dart';
import '../theme.dart';
import 'fit_words.dart';
import 'material.dart';
import 'tap.dart';

const _rowPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 10);

/// The layout all rows share: something in front, two lines, something behind.
class _RowBody extends StatelessWidget {
  const _RowBody({
    required this.title,
    required this.pressed,
    this.subtitle,
    this.lead,
    this.tail,
    this.titleColor,
    this.padding = _rowPadding,
  });

  final String title;
  final bool pressed;
  final String? subtitle;
  final Widget? lead;
  final Widget? tail;
  final Color? titleColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      color: pressed ? p.text.withValues(alpha: 0.05) : null,
      padding: padding,
      child: Row(
        children: [
          if (lead != null) ...[lead!, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FitWords(
                  child: Text(
                    title,
                    style: GText.body.copyWith(
                      color: titleColor ?? p.text,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: GText.small.copyWith(color: p.secondary),
                  ),
                ],
              ],
            ),
          ),
          if (tail != null) ...[const SizedBox(width: GSpace.m), tail!],
        ],
      ),
    );
  }
}

/// A line in a list of settings or facts. With [onTap] it shows a chevron.
class GRow extends StatelessWidget {
  const GRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.lead,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.padding = _rowPadding,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Instead of [icon], for example a [PersonBadge] or a plate.
  final Widget? lead;

  /// Quiet text at the right.
  final String? value;

  /// Instead of [value] and the chevron.
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = danger ? p.bad : p.text;
    final tail =
        trailing ??
        (value == null && (onTap == null || danger)
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 124),
                      child: Text(
                        value!,
                        textAlign: TextAlign.end,
                        style: GText.number.copyWith(
                          color: p.secondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 24,
                      color: p.secondary,
                    ),
                ],
              ));
    Widget body(bool pressed) => _RowBody(
      title: title,
      subtitle: subtitle,
      pressed: pressed,
      padding: padding,
      titleColor: color,
      lead: lead ?? (icon == null ? null : Icon(icon, color: color)),
      tail: tail,
    );
    if (onTap == null) return MergeSemantics(child: body(false));
    return GTap(onTap: onTap, builder: (context, pressed) => body(pressed));
  }
}

/// Puts a hairline between rows, starting where their text starts.
class GRowGroup extends StatelessWidget {
  const GRowGroup({super.key, required this.children, this.indent = 20});

  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) Divider(indent: indent),
          child,
        ],
      ],
    );
  }
}

/// A switch without the row, for tight places. Needs a [label] to read aloud.
class GSwitch extends StatelessWidget {
  const GSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return GTap(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      label: label,
      toggled: value,
      button: false,
      focusRadius: BorderRadius.circular(GRadius.round),
      builder: (context, pressed) => SizedBox(
        height: 48,
        width: 52,
        child: Center(
          child: _Track(value: value, on: onChanged != null),
        ),
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.value, required this.on});

  final bool value;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const time = Duration(milliseconds: 150);
    final off = p.isDark ? const Color(0xFF4A546B) : const Color(0xFFB6BDCB);
    return Opacity(
      opacity: on ? 1 : 0.5,
      child: AnimatedContainer(
        duration: time,
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? GColors.cobalt : off,
          borderRadius: BorderRadius.circular(GRadius.round),
        ),
        child: AnimatedAlign(
          duration: time,
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: const SizedBox.square(
            dimension: 24,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: GColors.paper,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row with a switch at the right, the whole row reacts.
class GSwitchRow extends StatelessWidget {
  const GSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
    this.padding = _rowPadding,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GTap(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      toggled: value,
      button: false,
      builder: (context, pressed) => _RowBody(
        title: title,
        subtitle: subtitle,
        pressed: pressed,
        padding: padding,
        lead: icon == null ? null : Icon(icon),
        tail: _Track(value: value, on: onChanged != null),
      ),
    );
  }
}

String? _extra(num? price) {
  if (price == null || price == 0) return null;
  return price > 0 ? '+ ${chf(price)}' : chf(price);
}

class _PriceTail extends StatelessWidget {
  const _PriceTail(this.text, this.selected);

  final String text;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GText.number.copyWith(
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? context.palette.text : context.palette.secondary,
      ),
    );
  }
}

/// Take as many as you like: extras of a dish. [price] is added at the right.
class GCheckRow extends StatelessWidget {
  const GCheckRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.price,
    this.padding = _rowPadding,
  });

  final String title;
  final String? subtitle;
  final num? price;
  final bool value;

  /// `null` greys the row out, for example when the limit is reached.
  final ValueChanged<bool>? onChanged;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final extra = _extra(price);
    return GTap(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      checked: value,
      button: false,
      builder: (context, pressed) => _RowBody(
        title: title,
        subtitle: subtitle,
        pressed: pressed,
        padding: padding,
        titleColor: onChanged == null ? p.secondary : null,
        lead: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: value ? GColors.cobalt : Colors.transparent,
            borderRadius: GRadius.tagAll,
            border: Border.all(
              color: value ? GColors.cobalt : p.secondary,
              width: 2,
            ),
          ),
          child: value
              ? const Icon(Icons.check_rounded, size: 20, color: GColors.paper)
              : null,
        ),
        tail: extra == null ? null : _PriceTail(extra, value),
      ),
    );
  }
}

/// Take exactly one: size, delivery time, address.
class GRadioRow extends StatelessWidget {
  const GRadioRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.price,
    this.padding = _rowPadding,
  });

  final String title;
  final String? subtitle;
  final num? price;
  final bool selected;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final extra = _extra(price);
    return GTap(
      onTap: onTap,
      checked: selected,
      inGroup: true,
      button: false,
      builder: (context, pressed) => _RowBody(
        title: title,
        subtitle: subtitle,
        pressed: pressed,
        padding: padding,
        titleColor: onTap == null ? p.secondary : null,
        lead: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? GColors.paper : Colors.transparent,
            border: Border.all(
              color: selected ? GColors.cobalt : p.secondary,
              width: selected ? 8 : 2,
            ),
          ),
        ),
        tail: extra == null ? null : _PriceTail(extra, selected),
      ),
    );
  }
}

/// The name of a part of the screen, with one optional action at the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.action,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 8),
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitWords(
                    child: Text(
                      title,
                      style: GText.heading.copyWith(color: p.text),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: GText.small.copyWith(color: p.secondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: GSpace.m),
            GTextAction(
              action!,
              onTap: onAction,
              alignment: Alignment.centerRight,
            ),
          ],
        ],
      ),
    );
  }
}

/// A quiet action that is only text, for example "See all".
class GTextAction extends StatelessWidget {
  const GTextAction(
    this.label, {
    super.key,
    required this.onTap,
    this.alignment = Alignment.center,
  });

  final String label;
  final VoidCallback? onTap;

  /// Where a short text sits in the 48 px that react to the finger.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GTap(
      onTap: onTap,
      builder: (context, pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Align(
          alignment: alignment,
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: GText.smallStrong.copyWith(
              color: onTap == null
                  ? p.secondary
                  : p.accent.withValues(alpha: pressed ? 0.6 : 1),
            ),
          ),
        ),
      ),
    );
  }
}
