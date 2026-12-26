import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/ui/kit.dart';

void main() {
  testWidgets('Zoomed fills the screen, draws smaller, and taps and flights still land', (tester) async {
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(1179, 2556)
      ..padding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    final box = GlobalKey();
    var taps = 0;
    late MediaQueryData inside;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => Zoomed(zoom: 0.8, child: child!),
        home: Builder(
          builder: (context) {
            inside = MediaQuery.of(context);
            return Align(
              alignment: Alignment.bottomRight,
              child: GestureDetector(
                onTap: () => taps++,
                child: ColoredBox(
                  key: box,
                  color: GColors.ink,
                  child: const SizedBox.square(dimension: 100),
                ),
              ),
            );
          },
        ),
      ),
    );

    const screen = Size(393, 852);
    expect(inside.size, screen / 0.8);
    expect(inside.padding.top, closeTo(59 / 0.8, 0.01));
    final drawn = tester.renderObject<RenderBox>(find.byKey(box));
    final corner = drawn.localToGlobal(Offset.zero);
    expect(corner.dx, closeTo(screen.width - 80, 0.01));
    expect(corner.dy, closeTo(screen.height - 80, 0.01));
    await tester.tapAt(corner + const Offset(3, 3));
    expect(taps, 1);

    // The flying plate counts in the units of the app, not of the glass.
    final spot = globalRectOf(box.currentContext!)!;
    expect(spot.size, const Size.square(100));
    expect(spot.right, closeTo(inside.size.width, 0.01));
  });
}
