import 'dart:async';
import 'dart:math' as math;

import '../../core/format.dart';
import '../theme.dart';
import 'buttons.dart';
import 'fit_words.dart';
import 'material.dart';
import 'plates.dart';
import 'rows.dart';

/// Opens a sheet from the bottom. The content scrolls when it is too long,
/// [footer] (the main action) always stays visible, also above the keyboard.
///
/// Language and state must be provided above the [Navigator].
Future<T?> showGSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  WidgetBuilder? footer,
  String? title,
  double maxHeight = 0.92,
  EdgeInsets padding = const EdgeInsets.fromLTRB(20, 4, 20, 20),
  bool dismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    barrierColor: const Color(0x8C000000),
    builder: (context) => GSheet(
      title: title,
      maxHeight: maxHeight,
      padding: padding,
      footer: footer == null ? null : Builder(builder: footer),
      child: Builder(builder: builder),
    ),
  );
}

/// The frame of a sheet. Use [showGSheet] to open one.
class GSheet extends StatelessWidget {
  const GSheet({
    super.key,
    required this.child,
    this.title,
    this.footer,
    this.maxHeight = 0.92,
    this.padding = const EdgeInsets.fromLTRB(20, 4, 20, 20),
  });

  final Widget child;
  final String? title;
  final Widget? footer;

  /// Share of the screen height.
  final double maxHeight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final safe = keyboard > 0 ? 0.0 : media.viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxHeight: media.size.height * maxHeight),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: GRadius.sheetTop,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: p.isDark ? p.secondary : const Color(0xFFCDD3DF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Semantics(
                  header: true,
                  child: FitWords(
                    child: Text(
                      title!,
                      style: GText.title.copyWith(color: p.text),
                    ),
                  ),
                ),
              ),
            Flexible(
              child: SingleChildScrollView(
                padding: footer == null
                    ? padding + EdgeInsets.only(bottom: safe)
                    : padding,
                child: child,
              ),
            ),
            if (footer != null)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + safe),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// Asks before something that cannot be undone. `true` when confirmed.
Future<bool> showGDialog(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String? cancelLabel,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x8C000000),
    builder: (context) {
      final p = context.palette;
      return Dialog(
        insetPadding: const EdgeInsets.all(GSpace.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitWords(
                  child: Text(
                    title,
                    style: GText.heading.copyWith(color: p.text),
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 8),
                  Text(message, style: GText.body.copyWith(color: p.secondary)),
                ],
                const SizedBox(height: 24),
                GButton(
                  confirmLabel,
                  kind: danger ? GButtonKind.danger : GButtonKind.primary,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: 4),
                Center(
                  child: GTextAction(
                    cancelLabel ?? context.tr('Not now', 'Nicht jetzt'),
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// A short message near the bottom that goes away by itself.
abstract final class GToast {
  static OverlayEntry? _entry;

  static void show(
    BuildContext context,
    String message, {
    IconData? icon,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),

    /// Distance to the lower edge, on top of the system bar. Raise it on
    /// screens with a bottom bar and a button (about 164).
    double bottom = 96,
  }) {
    hide();
    final overlay = Overlay.of(context);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => themes.wrap(
        _Toast(
          message: message,
          icon: icon,
          actionLabel: actionLabel,
          onAction: onAction,
          duration: duration,
          bottom: bottom,
          onGone: () {
            if (_entry == entry) hide();
          },
        ),
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  static void hide() {
    final entry = _entry;
    _entry = null;
    // Not mounted: the whole overlay went away before the toast did.
    if (entry == null || !entry.mounted) return;
    entry
      ..remove()
      ..dispose();
  }
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.duration,
    required this.bottom,
    required this.onGone,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final double bottom;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..forward();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () async {
      await _in.reverse();
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final safe = math.max(
      MediaQuery.viewPaddingOf(context).bottom + widget.bottom,
      MediaQuery.viewInsetsOf(context).bottom + 12,
    );
    return Positioned(
      left: GSpace.l,
      right: GSpace.l,
      bottom: safe,
      child: FadeTransition(
        opacity: _in,
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: p.text,
                borderRadius: GRadius.controlAll,
                boxShadow: GShadow.float,
              ),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 22, color: p.background),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        widget.message,
                        style: GText.smallStrong.copyWith(color: p.background),
                      ),
                    ),
                  ),
                  if (widget.actionLabel != null) ...[
                    const SizedBox(width: 12),
                    Theme(
                      // The toast is the reverse of the page.
                      data: gryffTheme(dark: !p.isDark),
                      child: GTextAction(
                        widget.actionLabel!,
                        onTap: () {
                          widget.onAction?.call();
                          widget.onGone();
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a widget is on the screen, for [FlyingPlate.launch].
Rect? globalRectOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// A plate that rolls from its place into the basket bar.
class FlyingPlate extends StatelessWidget {
  const FlyingPlate._(this._move, this.image, this.from, this.to);

  final Animation<double> _move;
  final String? image;
  final Rect from;
  final Rect to;

  /// Ends when the plate has arrived: change the number in the bar then.
  /// With "reduce motion" it ends at once.
  static Future<void> launch(
    BuildContext context, {
    required String? image,
    required Rect? from,
    required Rect? to,
    Duration duration = const Duration(milliseconds: 620),
  }) async {
    if (from == null || to == null) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    final controller = AnimationController(vsync: overlay, duration: duration);
    // The overlay does not have to start at the corner of the screen.
    final box = overlay.context.findRenderObject()! as RenderBox;
    final shift = -box.localToGlobal(Offset.zero);
    final entry = OverlayEntry(
      builder: (_) =>
          FlyingPlate._(controller, image, from.shift(shift), to.shift(shift)),
    );
    overlay.insert(entry);
    try {
      await controller.forward().orCancel;
    } on TickerCanceled {
      // The screen went away, so did the plate.
    } finally {
      if (entry.mounted) entry.remove();
      entry.dispose();
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final big = from.shortestSide;
    final small = math.min(to.shortestSide, 36.0);
    // First a small hop up, then down into the bar.
    final a = from.center;
    final c = to.center;
    final b = Offset(a.dx + (c.dx - a.dx) * 0.35, math.min(a.dy, c.dy) - 60);
    final turns = (c.dx >= a.dx ? 1 : -1) * 1.25;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _move,
        child: PlateImage(image, size: big),
        builder: (context, child) {
          final t = Curves.easeInOutCubic.transform(_move.value);
          final at =
              a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + c * (t * t);
          final scale = 1 + (small / big - 1) * t;
          return Stack(
            children: [
              Positioned(
                left: at.dx - big / 2,
                top: at.dy - big / 2,
                child: Transform.rotate(
                  angle: turns * 2 * math.pi * t,
                  child: Transform.scale(scale: scale, child: child),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
