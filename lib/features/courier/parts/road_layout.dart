import 'dart:math' as math;

import '../../../ui/kit.dart';

/// A map with a panel at the lower edge. The panel takes the height it needs,
/// the map gets the rest and reaches a little under the round corners.
/// On a tablet the map fills the screen and the panel floats over it.
class RoadLayout extends StatelessWidget {
  const RoadLayout({super.key, required this.map, required this.panel, this.top, this.minMap = 150});

  final Widget map;
  final Widget panel;

  /// Lies over the map, below the status bar.
  final Widget? top;

  /// Height of the map that always stays free.
  final double minMap;

  static const _card = 420.0;

  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 840;

  /// The part of the map that lies under the panel.
  static EdgeInsets covered(BuildContext context) => isWide(context)
      ? const EdgeInsets.only(left: _card + GSpace.l)
      : const EdgeInsets.only(bottom: GRadius.sheet);

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return CustomMultiChildLayout(
      delegate: _Split(minMap + safe.top, card: isWide(context) ? _card : null, bottom: safe.bottom),
      children: [
        LayoutId(id: 'map', child: map),
        if (top != null)
          LayoutId(
            id: 'top',
            child: SafeArea(
              bottom: false,
              child: Padding(padding: const EdgeInsets.all(GSpace.m), child: top),
            ),
          ),
        LayoutId(id: 'panel', child: panel),
      ],
    );
  }
}

class _Split extends MultiChildLayoutDelegate {
  _Split(this.minMap, {required this.card, required this.bottom});

  final double minMap;

  /// Width of the floating panel, null when it takes the whole width.
  final double? card;
  final double bottom;

  @override
  void performLayout(Size size) {
    if (card case final width?) return _float(size, width);
    final wide = BoxConstraints(minWidth: size.width, maxWidth: size.width);
    final most = math.max(size.height * 0.5, size.height - minMap);
    final panel = layoutChild('panel', wide.copyWith(maxHeight: most));
    final map = size.height - panel.height;
    layoutChild('map', BoxConstraints.tight(Size(size.width, map + GRadius.sheet)));
    positionChild('map', Offset.zero);
    positionChild('panel', Offset(0, map));
    if (hasChild('top')) {
      layoutChild('top', wide.copyWith(maxHeight: size.height));
      positionChild('top', Offset.zero);
    }
  }

  void _float(Size size, double width) {
    final below = GSpace.l + bottom;
    final panel = layoutChild(
      'panel',
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: math.max(0, size.height - minMap - below)),
    );
    layoutChild('map', BoxConstraints.tight(size));
    positionChild('map', Offset.zero);
    positionChild('panel', Offset(GSpace.l, size.height - panel.height - below));
    if (hasChild('top')) {
      layoutChild('top', BoxConstraints.tightFor(width: width + 2 * GSpace.m));
      positionChild('top', const Offset(GSpace.l - GSpace.m, 0));
    }
  }

  @override
  bool shouldRelayout(_Split old) => old.minMap != minMap || old.card != card || old.bottom != bottom;
}

/// What stands in the panel of one step: content that scrolls if it must,
/// and the action below it that never moves out of reach.
class StepPanel extends StatelessWidget {
  const StepPanel({super.key, required this.child, required this.action, this.header, this.padding = _side});

  static const _side = EdgeInsets.fromLTRB(20, 20, 20, 0);

  /// Touches the edges of the panel, for a block of colour.
  final Widget? header;
  final Widget child;
  final Widget action;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?header,
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 16), child: action),
      ],
    );
  }
}

/// The panel itself: rises and shrinks when the step changes.
class RoadPanel extends StatelessWidget {
  const RoadPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final wide = RoadLayout.isWide(context);
    final shape = wide ? BorderRadius.circular(GRadius.sheet) : GRadius.sheetTop;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: shape,
        boxShadow: GShadow.float,
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: SafeArea(
          top: false,
          bottom: !wide,
          child: AnimatedSize(
            duration: still ? const Duration(milliseconds: 1) : const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Two answers of the same height next to each other.
class TwoButtons extends StatelessWidget {
  const TwoButtons(this.first, this.second, {super.key, this.split = (1, 1)});

  final Widget first;
  final Widget second;
  final (int, int) split;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: split.$1, child: first),
          const SizedBox(width: GSpace.m),
          Expanded(flex: split.$2, child: second),
        ],
      ),
    );
  }
}
