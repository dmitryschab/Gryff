import '../theme.dart';
import 'material.dart';
import 'tap.dart';

/// A flat surface with round corners. No shadow, ever.
class GCard extends StatelessWidget {
  const GCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(GSpace.l),
    this.color,
    this.onTap,
    this.selected = false,
    this.outlined = false,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Default: white on light, the night card on dark.
  final Color? color;
  final VoidCallback? onTap;
  final bool selected;

  /// A hairline, for a white card on a white page.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fill = color ?? p.surface;
    Widget body(bool pressed) => Container(
      width: double.infinity,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: pressedShade(fill, pressed),
        borderRadius: GRadius.cardAll,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: GRadius.cardAll,
        border: selected
            ? Border.all(color: p.accent, width: 2)
            : outlined
            ? Border.all(color: p.line, width: 1.5)
            : null,
      ),
      child: child,
    );
    if (onTap == null) return body(false);
    return GTap(
      onTap: onTap,
      selected: selected ? true : null,
      focusRadius: GRadius.cardAll,
      builder: (context, pressed) => body(pressed),
    );
  }
}

/// A card that floats over the map.
class MapCard extends StatelessWidget {
  const MapCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(GSpace.l),
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.palette.surface,
        borderRadius: GRadius.cardAll,
        boxShadow: GShadow.float,
      ),
      child: child,
    );
  }
}

/// A panel fixed to the lower edge of a map screen. Keeps clear of the
/// system bar, rounds only its upper corners.
class MapPanel extends StatelessWidget {
  const MapPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: GRadius.sheetTop,
        boxShadow: GShadow.float,
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A small round label on the map: "8 min", a street name.
class MapPill extends StatelessWidget {
  const MapPill(this.text, {super.key, this.icon, this.color});

  final String text;
  final IconData? icon;

  /// Fill. The text turns white on ink and cobalt.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fill = color ?? p.surface;
    final ink = fill.computeLuminance() < 0.3 ? GColors.paper : GColors.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(GRadius.round),
        boxShadow: GShadow.float,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: ink),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GText.number.copyWith(color: ink, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
