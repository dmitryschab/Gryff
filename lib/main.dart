import 'package:flutter/services.dart';

import 'core/catalog.dart';
import 'core/demo_director.dart';
import 'core/format.dart';
import 'core/geo/basel_geo.dart';
import 'core/store.dart';
import 'features/shell/app_shell.dart';
import 'ui/kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _keepPhonesUpright();
  // The native splash screen stays until the first frame, so load first.
  final (restaurants, geo) = await (loadCatalog(rootBundle), BaselGeo.load(rootBundle)).wait;
  final store = GryffStore(restaurants: restaurants, geo: geo);
  DemoDirector(store).start();
  runApp(GryffApp(store: store));
}

/// Tablets may turn, phones stay in portrait.
void _keepPhonesUpright() {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  if (view.physicalSize.shortestSide / view.devicePixelRatio < 600) {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
}

/// How large the whole interface is drawn. 1 is the size in docs/DESIGN.md.
const appZoom = 0.8;

class GryffApp extends StatelessWidget {
  const GryffApp({super.key, required this.store});

  final GryffStore store;

  @override
  Widget build(BuildContext context) {
    return GryffScope(
      store: store,
      child: _StoreLang(
        child: MaterialApp(
          title: 'Gryff',
          debugShowCheckedModeBanner: false,
          theme: gryffTheme(),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              // iPhones say "reduce motion" in a flag of its own.
              data: media.copyWith(disableAnimations: media.disableAnimations || media.reduceMotion),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: Zoomed(zoom: appZoom, child: child!),
              ),
            );
          },
          home: const AppShell(),
        ),
      ),
    );
  }
}

/// Hands the chosen language to all texts.
class _StoreLang extends StatelessWidget {
  const _StoreLang({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LangScope(lang: GryffScope.of(context).lang, child: child);
}
