import 'dart:math' as math;

import '../theme.dart';
import 'buttons.dart';
import 'material.dart';

/// A dish seen from straight above: `assets/plates/[name].webp`.
/// Shows an empty plate when there is no picture.
class PlateImage extends StatelessWidget {
  const PlateImage(this.name, {super.key, required this.size, this.label});

  /// File name without ending, or `null`.
  final String? name;
  final double size;

  /// Read aloud. Leave it out when the name of the dish stands next to it.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final empty = EmptyPlate(size: size);
    Widget child = empty;
    if (name != null) {
      final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
      child = Image.asset(
        'assets/plates/$name.webp',
        width: size,
        height: size,
        cacheWidth: math.min(math.max(pixels, 1), 720),
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        frameBuilder: (context, image, frame, sync) =>
            frame == null && !sync ? empty : image,
        errorBuilder: (context, error, stack) => empty,
      );
    }
    if (label == null) return ExcludeSemantics(child: child);
    return Semantics(label: label, image: true, child: child);
  }
}

/// A clean plate, drawn. [child] sits in the middle, for example an icon.
class EmptyPlate extends StatelessWidget {
  const EmptyPlate({super.key, required this.size, this.child});

  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _PlatePainter(),
      child: child == null
          ? null
          : SizedBox.square(
              dimension: size,
              child: Center(child: child),
            ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const edge = Color(0xFFCDD3DF);
    final fill = Paint();
    canvas.drawCircle(c, r, fill..color = edge);
    canvas.drawCircle(c, r - 1.2, fill..color = GColors.paper);
    canvas.drawCircle(c, r * 0.72, fill..color = const Color(0xFFE3E7EF));
    canvas.drawCircle(c, r * 0.72 - 1.2, fill..color = GColors.mist);
  }

  @override
  bool shouldRepaint(_PlatePainter old) => false;
}

enum PlateLayout {
  /// Three equal plates in a line, the outer two cut by the edge. For cards.
  row,

  /// A big, a middle and a small plate, loosely placed. For cards.
  scattered,

  /// One big and one small plate at the right, text has room at the top
  /// left. For headers.
  corner,

  /// One plate from above, cut by the lower edge. For dish sheets.
  hero,
}

/// A flat block in the plate colour of a restaurant with one to three plates.
class PlateStage extends StatelessWidget {
  const PlateStage({
    super.key,
    required this.color,
    required this.plates,
    this.height = 168,
    this.layout = PlateLayout.row,
    this.radius = GRadius.cardAll,
    this.child,
    this.childPadding = const EdgeInsets.all(GSpace.l),
  });

  final Color color;

  /// Image names. An empty list shows one empty plate.
  final List<String?> plates;
  final double height;
  final PlateLayout layout;

  /// Use [BorderRadius.zero] for a header that touches the screen edges.
  final BorderRadius radius;

  /// Lies over the plates: a tag, a heart, a title.
  final Widget? child;
  final EdgeInsets childPadding;

  /// Centre (x from the reference point, y from the top) and diameter,
  /// all as a share of the height.
  static List<(double, double, double)> _spots(PlateLayout layout, int n) {
    switch (layout) {
      case PlateLayout.row:
        return switch (n) {
          1 => const [(0, 0.5, 0.86)],
          2 => const [(-0.47, 0.5, 0.86), (0.47, 0.5, 0.86)],
          _ => const [(0, 0.5, 0.86), (-0.92, 0.5, 0.86), (0.92, 0.5, 0.86)],
        };
      case PlateLayout.scattered:
        return switch (n) {
          1 => const [(0.1, 0.62, 1.2)],
          2 => const [(-0.42, 0.62, 1.2), (0.62, 0.36, 0.76)],
          _ => const [
            (-0.48, 0.62, 1.2),
            (0.50, 0.27, 0.70),
            (1.03, 0.93, 0.72),
          ],
        };
      case PlateLayout.corner:
        return const [(-0.44, 0.60, 1.14), (-1.24, 1.02, 0.46)];
      case PlateLayout.hero:
        return const [(0, 0.60, 1.0), (-0.96, 0.10, 0.62), (0.98, 0.16, 0.56)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = plates.isEmpty ? const <String?>[null] : plates;
    final spots = _spots(layout, names.length);
    final count = math.min(names.length, spots.length);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        height: height,
        width: double.infinity,
        color: color,
        child: LayoutBuilder(
          builder: (context, box) {
            final origin = layout == PlateLayout.corner
                ? box.maxWidth
                : box.maxWidth / 2;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var i = 0; i < count; i++)
                  Positioned(
                    left: origin + (spots[i].$1 - spots[i].$3 / 2) * height,
                    top: (spots[i].$2 - spots[i].$3 / 2) * height,
                    child: PlateImage(names[i], size: spots[i].$3 * height),
                  ),
                if (child != null)
                  Positioned.fill(
                    child: Padding(
                      padding: childPadding,
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(color: GColors.ink),
                        child: child!,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Nothing here yet: an empty plate, one sentence and one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.all(GSpace.xxl),
  });

  final String message;

  /// Lies on the empty plate.
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: EmptyPlate(
                size: 132,
                child: icon == null
                    ? null
                    : Icon(icon, size: 40, color: GColors.slate),
              ),
            ),
            const SizedBox(height: GSpace.side),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: GText.subheading.copyWith(color: context.palette.text),
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: GSpace.side),
              GButton(
                actionLabel!,
                onPressed: onAction,
                kind: GButtonKind.dark,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
