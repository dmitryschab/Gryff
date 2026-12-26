import '../../core/format.dart';
import '../theme.dart';
import 'fit_words.dart';
import 'material.dart';
import 'tap.dart';

enum GButtonKind {
  /// The one main action of a screen.
  primary,

  /// Quiet fill, for the second choice.
  soft,

  /// Only a line, for use on a coloured or grey surface.
  outline,

  /// Decline, cancel, delete.
  danger,

  /// Black on light, white on dark. Strong, but not the main action.
  dark,
}

enum GButtonSize {
  /// 56 px.
  normal,

  /// 64 px, for the courier.
  large,
}

/// `GButton('Place order', trailing: chf(48.5), onPressed: ...)`
class GButton extends StatelessWidget {
  const GButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.kind = GButtonKind.primary,
    this.size = GButtonSize.normal,
    this.icon,
    this.trailing,
    this.busy = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final GButtonKind kind;
  final GButtonSize size;
  final IconData? icon;

  /// Text on the right side, usually a price.
  final String? trailing;

  /// Shows a spinner and ignores taps, keeps its colour.
  final bool busy;

  /// Full width. With `false` the button is as wide as its text.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onPressed != null || busy;
    var (Color fill, Color text) = switch (kind) {
      GButtonKind.primary => (GColors.cobalt, GColors.paper),
      GButtonKind.soft => (p.fill, p.text),
      GButtonKind.outline => (Colors.transparent, p.text),
      GButtonKind.danger => (p.badSoft, p.bad),
      GButtonKind.dark => (p.text, p.background),
    };
    if (!enabled) {
      fill = kind == GButtonKind.outline ? Colors.transparent : p.fill;
      text = p.secondary;
    }
    final large = size == GButtonSize.large;
    final style = (large ? GText.subheading : GText.bodyStrong).copyWith(
      color: text,
      fontWeight: FontWeight.w700,
      height: 1.2,
    );

    final name = FitWords(
      child: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: trailing == null ? TextAlign.center : TextAlign.start,
        style: style,
      ),
    );
    final lead = busy
        ? SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 3, color: text),
          )
        : icon == null
        ? null
        : Icon(icon, size: large ? 26 : 22, color: text);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (lead != null) ...[lead, const SizedBox(width: GSpace.s)],
        if (trailing == null)
          Flexible(child: name)
        else ...[
          if (expand) Expanded(child: name) else Flexible(child: name),
          const SizedBox(width: GSpace.m),
          Text(
            trailing!,
            maxLines: 1,
            softWrap: false,
            style: style.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
    final height = large ? 64.0 : 56.0;
    return GTap(
      onTap: busy ? null : onPressed,
      shrink: true,
      label: [
        label,
        ?trailing,
        if (busy) context.tr('in progress', 'läuft'),
      ].join(', '),
      builder: (context, pressed) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        alignment: expand ? Alignment.center : null,
        decoration: BoxDecoration(
          color: pressedShade(fill, pressed),
          borderRadius: GRadius.controlAll,
          border: kind == GButtonKind.outline
              ? Border.all(color: enabled ? text : p.line, width: 1.5)
              : null,
        ),
        child: content,
      ),
    );
  }
}

enum GIconButtonKind {
  /// Only the icon.
  plain,

  /// On a quiet round fill.
  soft,

  /// White and round with the one shadow, over a map or a plate stage.
  floating,
}

/// A round 48 px button. [label] is read aloud and shown on long press.
class GIconButton extends StatelessWidget {
  const GIconButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = GIconButtonKind.plain,
    this.color,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final GIconButtonKind kind;
  final Color? color;

  /// A small number at the top right, hidden when 0.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fill = switch (kind) {
      GIconButtonKind.plain => Colors.transparent,
      GIconButtonKind.soft => p.fill,
      GIconButtonKind.floating => p.surface,
    };
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: GTap(
        onTap: onPressed,
        label: badge > 0 ? '$label, $badge' : label,
        shrink: true,
        focusRadius: BorderRadius.circular(GRadius.round),
        builder: (context, pressed) => SizedBox.square(
          dimension: 48,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: pressedShade(fill, pressed),
                    boxShadow: kind == GIconButtonKind.floating
                        ? GShadow.float
                        : null,
                  ),
                  child: Icon(
                    icon,
                    size: 24,
                    color: onPressed == null ? p.secondary : color ?? p.text,
                  ),
                ),
              ),
              if (badge > 0) Positioned(top: 2, right: 0, child: GBadge(badge)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A gold dot with a number: something waits here.
class GBadge extends StatelessWidget {
  const GBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 20),
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: GColors.gold,
        borderRadius: BorderRadius.circular(GRadius.round),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          count > 99 ? '99+' : '$count',
          textScaler: TextScaler.noScaling,
          style: GText.label.copyWith(
            color: GColors.ink,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ),
    );
  }
}
