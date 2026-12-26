import '../../../ui/kit.dart';

/// The bottom bar standing on its side, for tablets.
class SideRail extends StatelessWidget {
  const SideRail({super.key, required this.items, required this.index, required this.onChanged});

  final List<GBarItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: 108,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        right: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              const GryffMark(size: 40),
              const SizedBox(height: 20),
              for (final (i, item) in items.indexed) _item(p, i, item),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(GPalette p, int i, GBarItem item) {
    final active = i == index;
    final color = active ? p.accent : p.secondary;
    return GTap(
      onTap: () => onChanged(i),
      selected: active,
      inGroup: true,
      label: item.badge > 0 ? '${item.label}, ${item.badge}' : item.label,
      builder: (context, pressed) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: active
              ? p.accentSoft
              : pressed
              ? p.fill
              : null,
          borderRadius: GRadius.controlAll,
        ),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(active ? item.activeIcon ?? item.icon : item.icon, size: 28, color: color),
                if (item.badge > 0) Positioned(left: 18, top: -4, child: GBadge(item.badge)),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                style: GText.label.copyWith(color: color, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
