import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/ui/kit.dart';

/// Renders widgets to `build/shots/<name>.png` with the real fonts and
/// pictures. Everything is read straight from the project folder, so it works
/// with `--no-test-assets` and several runs do not get in each other's way.
///
/// ```dart
/// void main() {
///   setUpAll(loadAppFonts);
///   testWidgets('home', (tester) async {
///     await shoot(tester, 'home', const HomeScreen(), lang: Lang.de);
///   });
/// }
/// ```
Future<void> loadAppFonts() async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // rootBundle.loadString and the like, for data files.
  binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (
    message,
  ) async {
    final key = Uri.decodeFull(
      String.fromCharCodes(message!.buffer.asUint8List()),
    );
    try {
      return await _bundle.load(key);
    } on FlutterError {
      return null;
    }
  });

  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final file in files) {
      final bytes = File(file).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  const fonts = 'assets/fonts';
  await family('Archivo', [
    for (final w in [400, 500, 600, 700, 800]) '$fonts/Archivo-$w.ttf',
  ]);
  await family('ArchivoWide', [
    for (final w in [800, 900]) '$fonts/ArchivoWide-$w.ttf',
  ]);
  final sdk =
      Platform.environment['FLUTTER_ROOT'] ??
      Platform.resolvedExecutable
          .replaceAll(r'\', '/')
          .split('/bin/cache/')
          .first;
  await family('MaterialIcons', [
    '$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  ]);
}

/// Puts [widget] on a phone, waits for pictures and [settle], runs [act]
/// (taps, scrolls) and saves the picture.
///
/// Use [wrap] for things that must lie above the navigator, for example
/// `wrap: (child) => GryffScope(store: store, child: child)`.
Future<File> shoot(
  WidgetTester tester,
  String name,
  Widget widget, {
  Size size = const Size(412, 915),
  double dpr = 2,
  Lang lang = Lang.en,
  bool dark = false,
  Duration settle = const Duration(milliseconds: 600),
  double textScale = 1,
  bool reduceMotion = false,
  EdgeInsets safe = const EdgeInsets.only(top: 32, bottom: 20),
  Widget Function(Widget child)? wrap,
  Future<void> Function()? act,
}) async {
  final view = tester.view;
  view.devicePixelRatio = dpr;
  view.physicalSize = size * dpr;
  final padding = FakeViewPadding(
    left: safe.left * dpr,
    top: safe.top * dpr,
    right: safe.right * dpr,
    bottom: safe.bottom * dpr,
  );
  view.padding = padding;
  view.viewPadding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: gryffTheme(dark: dark),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    home: widget,
  );
  if (wrap != null) app = wrap(app);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shotKey,
      child: DefaultAssetBundle(
        bundle: _bundle,
        child: LangScope(lang: lang, child: app),
      ),
    ),
  );
  await loadPictures(tester);
  await pumpFor(tester, settle);
  if (act != null) {
    await act();
    await loadPictures(tester);
  }
  return snap(tester, name);
}

/// Lets [time] pass in small steps. Safe with endless animations.
Future<void> pumpFor(WidgetTester tester, Duration time) async {
  const step = Duration(milliseconds: 50);
  for (var left = time; left > Duration.zero; left -= step) {
    await tester.pump(left < step ? left : step);
  }
}

/// Saves what is on screen right now, for more pictures after [shoot].
Future<File> snap(WidgetTester tester, String name) async {
  // Tests draw shadows as black blocks unless told otherwise.
  debugDisableShadows = false;
  try {
    final boundary =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    void repaint(RenderObject o) {
      o.markNeedsPaint();
      o.visitChildren(repaint);
    }

    repaint(boundary);
    await tester.pump();
    final file = File('build/shots/$name.png');
    await tester.runAsync(() async {
      final image = await boundary.toImage(
        pixelRatio: tester.view.devicePixelRatio,
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(png!.buffer.asUint8List());
    });
    return file;
  } finally {
    debugDisableShadows = true;
  }
}

/// Decodes every picture in the tree, also those that only appear once
/// others are there.
Future<void> loadPictures(WidgetTester tester) async {
  final seen = <Object>{};
  for (var round = 0; round < 5; round++) {
    final jobs = <Future<void>>[];
    void add(ImageProvider image, Element element) {
      if (!seen.add(image)) return;
      jobs.add(precacheImage(image, element, onError: (_, _) {}));
    }

    for (final element in find.byType(Image).evaluate()) {
      add((element.widget as Image).image, element);
    }
    for (final element in find.byType(DecoratedBox).evaluate()) {
      final decoration = (element.widget as DecoratedBox).decoration;
      if (decoration is BoxDecoration && decoration.image != null) {
        add(decoration.image!.image, element);
      }
    }
    if (jobs.isEmpty && round > 0) break;
    var ready = false;
    final all = Future.wait(jobs).then((_) => ready = true);
    // The decoder works outside of the fake time of the test, its answers
    // arrive with a pump. So take turns.
    for (var i = 0; i < 100 && !ready; i++) {
      await tester.runAsync(
        () => Future.any([
          all,
          Future<void>.delayed(const Duration(milliseconds: 20)),
        ]),
      );
      await tester.pump();
    }
    if (!ready) debugPrint('Some pictures did not load in time.');
  }
}

final _shotKey = GlobalKey();
final _bundle = _DiskBundle();

/// Reads from the project folder instead of the built asset folder.
class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key == 'AssetManifest.bin') {
      // Empty: every picture has one size only.
      final empty = const StandardMessageCodec().encodeMessage(
        <String, Object>{},
      )!;
      return SynchronousFuture(empty);
    }
    final file = File(key);
    if (!file.existsSync()) {
      return Future.error(FlutterError('No such asset: $key'));
    }
    return SynchronousFuture(ByteData.sublistView(file.readAsBytesSync()));
  }
}
