import 'package:flutter/services.dart';

import '../../../core/format.dart';
import '../../../ui/kit.dart';
import 'shell_role.dart';

/// A slim black strip under the status bar to change sides. The app lies
/// below it as a sheet. With [visible] off only [child] is left, and it keeps
/// its state.
class DemoStrip extends StatelessWidget {
  const DemoStrip({
    super.key,
    required this.role,
    required this.onRole,
    required this.onSettings,
    required this.child,
    this.waiting = const {},
    this.visible = true,
  });

  final ShellRole role;
  final ValueChanged<ShellRole> onRole;
  final VoidCallback onSettings;

  /// How many things wait in each role. The current role shows none.
  final Map<ShellRole, int> waiting;
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Material(
      color: GColors.ink,
      child: Column(
        children: [
          if (visible)
            AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: Padding(
                padding: EdgeInsets.only(top: media.padding.top),
                child: _bar(context),
              ),
            ),
          Expanded(
            key: const ValueKey('app'),
            child: ClipRRect(
              borderRadius: visible
                  ? const BorderRadius.vertical(
                      top: Radius.circular(GRadius.card),
                    )
                  : BorderRadius.zero,
              child: MediaQuery(
                data: visible ? media.removePadding(removeTop: true) : media,
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 4),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  for (final r in ShellRole.values)
                    _Tab(
                      name: r.name(context),
                      active: r == role,
                      waiting: r == role ? 0 : waiting[r] ?? 0,
                      onTap: () => onRole(r),
                    ),
                ],
              ),
            ),
          ),
          GIconButton(
            Icons.tune_rounded,
            label: context.tr('Demo settings', 'Demo-Einstellungen'),
            color: GColors.paper,
            onPressed: onSettings,
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.name,
    required this.active,
    required this.waiting,
    required this.onTap,
  });

  final String name;
  final bool active;
  final int waiting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GTap(
      onTap: onTap,
      selected: active,
      inGroup: true,
      label: waiting > 0
          ? context.tr('$name, $waiting waiting', '$name, $waiting offen')
          : name,
      builder: (context, pressed) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: GText.smallStrong.copyWith(
                color: active || pressed ? GColors.paper : GColors.nightText,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            if (waiting > 0) ...[const SizedBox(width: 5), GBadge(waiting)],
          ],
        ),
      ),
    );
  }
}
