import 'dart:math' as math;

import '../theme.dart';
import 'buttons.dart';
import 'material.dart';
import 'tap.dart';

class GBarItem {
  const GBarItem(this.label, this.icon, {this.activeIcon, this.badge = 0});

  final String label;
  final IconData icon;

  /// Usually the filled version of [icon].
  final IconData? activeIcon;
  final int badge;
}

/// The navigation of a role, three to five items.
class GBottomBar extends StatelessWidget {
  const GBottomBar({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  final List<GBarItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.isDark ? p.surface : p.background,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final scaler = _labelScaler(context, box.maxWidth / items.length);
            return Row(
              children: [
                for (final (i, item) in items.indexed)
                  Expanded(child: _item(p, i, item, scaler)),
              ],
            );
          },
        ),
      ),
    );
  }

  static final _strong = GText.label.copyWith(fontWeight: FontWeight.w700);

  /// All labels get the same size, so that the longest one still fits.
  TextScaler _labelScaler(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    );
    var widest = 1.0;
    for (final item in items) {
      painter
        ..text = TextSpan(text: item.label, style: _strong)
        ..layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    final wanted = scaler.scale(13) / 13;
    return TextScaler.linear(wanted * math.min(1, (width - 6) / widest));
  }

  Widget _item(GPalette p, int i, GBarItem item, TextScaler scaler) {
    final active = i == index;
    final color = active ? p.accent : p.secondary;
    return GTap(
      onTap: () => onChanged(i),
      selected: active,
      inGroup: true,
      label: item.badge > 0 ? '${item.label}, ${item.badge}' : item.label,
      builder: (context, pressed) => Opacity(
        opacity: pressed ? 0.6 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    active ? item.activeIcon ?? item.icon : item.icon,
                    size: 26,
                    color: color,
                  ),
                  if (item.badge > 0)
                    Positioned(left: 16, top: -4, child: GBadge(item.badge)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                textScaler: scaler,
                style: _strong.copyWith(
                  color: color,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
