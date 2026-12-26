import '../../core/format.dart';
import '../../core/store.dart';
import '../../ui/kit.dart';
import 'widgets/demo_controls.dart';

/// Opens the demo settings. Works from the strip and from every role's profile.
Future<void> openDemoSettings(BuildContext context) => showGSheet<void>(
  context,
  title: context.tr('Demo settings', 'Demo-Einstellungen'),
  padding: EdgeInsets.zero,
  builder: (context) {
    final store = GryffScope.of(context);
    return DemoControls(
      autopilot: store.autopilot,
      onAutopilot: (value) => store.update(() => store.autopilot = value),
      speed: store.demoSpeed.round(),
      onSpeed: (value) => store.setDemoSpeed(value.toDouble()),
      lang: store.lang,
      onLang: (value) => store.update(() => store.lang = value),
      stripVisible: store.stripVisible,
      onStrip: (value) {
        Navigator.of(context).pop();
        store.update(() => store.stripVisible = value);
      },
      onReset: () {
        Navigator.of(context).pop();
        store.reset();
      },
    );
  },
);
