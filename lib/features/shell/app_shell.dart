import 'package:flutter/services.dart';

import '../../core/models.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import '../client/client_app.dart';
import '../courier/courier_app.dart';
import '../restaurant/restaurant_app.dart';
import 'demo_settings.dart';
import 'widgets/demo_strip.dart';
import 'widgets/role_picker.dart';
import 'widgets/shell_role.dart';

/// First screen, then the three roles side by side. Every role keeps its own
/// pages open while you look at another one.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final Set<AppRole> _opened = {};

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final role = store.role;
    if (role == null) {
      _opened.clear();
      return RolePicker(
        lang: store.lang,
        onLang: (lang) => store.update(() => store.lang = lang),
        onPick: (picked) => store.enter(AppRole.values[picked.index]),
      );
    }
    _opened.add(role);
    return DemoStrip(
      role: ShellRole.values[role.index],
      visible: store.stripVisible,
      waiting: {for (final r in AppRole.values) ShellRole.values[r.index]: store.waitingFor(r)},
      onRole: (picked) => store.enter(AppRole.values[picked.index]),
      onSettings: () => openDemoSettings(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final r in AppRole.values)
            if (_opened.contains(r)) _RoleHost(key: ValueKey(r), role: r, visible: r == role),
        ],
      ),
    );
  }
}

/// One role with its own theme and its own stack of pages.
class _RoleHost extends StatefulWidget {
  const _RoleHost({super.key, required this.role, required this.visible});

  final AppRole role;
  final bool visible;

  @override
  State<_RoleHost> createState() => _RoleHostState();
}

class _RoleHostState extends State<_RoleHost> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final dark = widget.role == AppRole.courier;
    return Offstage(
      offstage: !widget.visible,
      child: TickerMode(
        enabled: widget.visible,
        child: ExcludeFocus(
          excluding: !widget.visible,
          child: Theme(
            data: gryffTheme(dark: dark),
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
              child: NavigatorPopHandler(
                enabled: widget.visible,
                onPopWithResult: (_) => _navigator.currentState?.maybePop(),
                child: Navigator(
                  key: _navigator,
                  onGenerateInitialRoutes: (_, _) => [
                    MaterialPageRoute<void>(
                      builder: (_) => switch (widget.role) {
                        AppRole.customer => const ClientApp(),
                        AppRole.restaurant => const RestaurantApp(),
                        AppRole.courier => const CourierApp(),
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
