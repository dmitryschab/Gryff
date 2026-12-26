import '../theme.dart';
import 'material.dart';

/// The base of everything that can be tapped: press feedback, keyboard focus
/// and semantics, without a ripple.
class GTap extends StatefulWidget {
  const GTap({
    super.key,
    required this.onTap,
    required this.builder,
    this.onLongPress,
    this.label,
    this.selected,
    this.checked,
    this.toggled,
    this.inGroup,
    this.button = true,
    this.shrink = false,
    this.focusRadius = GRadius.controlAll,
  });

  /// `null` means disabled.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget Function(BuildContext context, bool pressed) builder;

  /// Read aloud instead of the texts inside.
  final String? label;
  final bool? selected;
  final bool? checked;
  final bool? toggled;
  final bool? inGroup;
  final bool button;

  /// Gives a little under the finger. For buttons, not for rows.
  final bool shrink;
  final BorderRadius focusRadius;

  @override
  State<GTap> createState() => _GTapState();
}

class _GTapState extends State<GTap> {
  bool _pressed = false;
  bool _focused = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final pressed = _pressed && enabled;
    var child = widget.builder(context, pressed);
    if (_focused) {
      child = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: widget.focusRadius,
          border: Border.all(color: context.palette.text, width: 2),
        ),
        child: child,
      );
    }
    if (widget.shrink) {
      child = AnimatedScale(
        scale: pressed ? 0.975 : 1,
        duration: const Duration(milliseconds: 90),
        child: child,
      );
    }
    return Semantics(
      container: true,
      button: widget.button,
      enabled: enabled,
      label: widget.label,
      selected: widget.selected,
      checked: widget.checked,
      toggled: widget.toggled,
      inMutuallyExclusiveGroup: widget.inGroup,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: enabled ? (_) => _press(true) : null,
          onTapUp: enabled ? (_) => _press(false) : null,
          onTapCancel: enabled ? () => _press(false) : null,
          child: child,
        ),
      ),
    );
  }
}

/// Darkens (or on dark lightens) a fill while the finger is down.
Color pressedShade(Color color, bool pressed) {
  if (!pressed) return color;
  if (color.a == 0) return const Color(0x14808898);
  final toward = color.computeLuminance() < 0.12 ? GColors.paper : GColors.ink;
  return Color.lerp(color, toward, 0.12)!;
}
