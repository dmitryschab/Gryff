import 'dart:math' as math;

import '../../../ui/kit.dart';

/// The parts of the menu, always in reach below the name.
class MenuTabs extends SliverPersistentHeaderDelegate {
  MenuTabs({
    required this.labels,
    required this.index,
    required this.scaler,
    required this.onTap,
  });

  final List<String> labels;
  final int index;
  final TextScaler scaler;
  final ValueChanged<int> onTap;

  double get _height => math.max(52, scaler.scale(14) * 1.4 + 32);

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: GColors.paper,
          border: Border(bottom: BorderSide(color: context.palette.line)),
        ),
        child: SizedBox.expand(
          child: _Bar(labels: labels, index: index, onTap: onTap),
        ),
      );

  @override
  bool shouldRebuild(MenuTabs old) =>
      old.index != index ||
      old.labels.length != labels.length ||
      old.labels.first != labels.first ||
      old.scaler != scaler;
}

class _Bar extends StatefulWidget {
  const _Bar({required this.labels, required this.index, required this.onTap});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  final _scroll = ScrollController();
  late final _keys = [for (final _ in widget.labels) GlobalKey()];

  @override
  void didUpdateWidget(_Bar old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tab = _keys[widget.index].currentContext?.findRenderObject();
      if (tab == null || !_scroll.hasClients) return;
      // Only this row moves, not the page around it.
      _scroll.position.ensureVisible(
        tab,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, label) in widget.labels.indexed)
            GTap(
              key: _keys[i],
              onTap: () => widget.onTap(i),
              selected: i == widget.index,
              inGroup: true,
              builder: (context, pressed) => Container(
                constraints: const BoxConstraints(minWidth: 48),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 3,
                      color: i == widget.index ? p.text : Colors.transparent,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  style: GText.smallStrong.copyWith(
                    color: i == widget.index || pressed ? p.text : p.secondary,
                    fontWeight: i == widget.index
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
