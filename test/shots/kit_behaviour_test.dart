import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/features/shell/widgets/demo_controls.dart';
import 'package:gryff/features/shell/widgets/demo_strip.dart';
import 'package:gryff/features/shell/widgets/role_picker.dart';
import 'package:gryff/features/shell/widgets/shell_role.dart';
import 'package:gryff/ui/kit.dart';

import 'harness.dart';

Future<void> _show(WidgetTester tester, Widget child, {bool dark = false}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: gryffTheme(dark: dark),
      home: Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(20), child: child),
        ),
      ),
    ),
  );
}

void _nothing([Object? _]) {}

void main() {
  setUpAll(loadAppFonts);

  for (final dark in [false, true]) {
    testWidgets('targets are big, named and readable, dark: $dark', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _show(
        tester,
        dark: dark,
        SingleChildScrollView(
          child: Column(
            children: [
              for (final kind in GButtonKind.values)
                GButton(kind.name, kind: kind, onPressed: _nothing),
              GIconButton(
                Icons.search_rounded,
                label: 'Search',
                onPressed: _nothing,
              ),
              GChip('Sushi', selected: true, onTap: _nothing),
              GChip('Pizza', selected: false, onTap: _nothing),
              QuantityStepper(value: 2, onChanged: _nothing),
              GTextAction('All', onTap: _nothing),
              GSwitch(value: true, onChanged: _nothing, label: 'Open'),
              GSwitchRow(title: 'Open', value: true, onChanged: _nothing),
              GCheckRow(title: 'Ginger', value: true, onChanged: _nothing),
              for (final tone in GTone.values) StatusTag(tone.name, tone: tone),
            ],
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  testWidgets('a busy or disabled button does not react', (tester) async {
    var taps = 0;
    await _show(tester, GButton('Go', busy: true, onPressed: () => taps++));
    await tester.tap(find.byType(GButton));
    await _show(tester, GButton('Go', onPressed: () => taps++));
    await tester.tap(find.byType(GButton));
    expect(taps, 1);
  });

  testWidgets('a button does not grow, however much room there is', (tester) async {
    await _show(tester, const GButton('Go', onPressed: _nothing));
    expect(tester.getSize(find.byType(GButton)).height, 56);
  });

  testWidgets('a swipe confirms once, half a swipe does not', (tester) async {
    var done = 0;
    await _show(
      tester,
      SwipeAction(label: 'Delivered', onConfirmed: () => done++),
    );
    final start =
        tester.getTopLeft(find.byType(SwipeAction)) + const Offset(30, 32);
    await tester.dragFrom(start, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(done, 0);
    await tester.dragFrom(start, const Offset(700, 0));
    await tester.pumpAndSettle();
    await tester.dragFrom(start, const Offset(700, 0));
    expect(done, 1);
  });

  for (final (name, seconds, calm) in [
    ('running', 3, false),
    ('running with reduced motion', 3, true),
    ('too late already', -1, false),
  ]) {
    testWidgets('the countdown reports the end once: $name', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: calm);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var ends = 0;
      await _show(
        tester,
        CountdownRing(
          deadline: DateTime.now().add(Duration(seconds: seconds)),
          total: const Duration(seconds: 30),
          onDone: () => ends++,
        ),
      );
      await pumpFor(tester, const Duration(seconds: 1));
      expect(ends, seconds > 0 ? 0 : 1);
      await pumpFor(tester, const Duration(seconds: 3));
      expect(find.text('0'), findsOneWidget);
      expect(ends, 1);
    });
  }

  testWidgets('a toast goes away, a new one replaces it', (tester) async {
    await _show(
      tester,
      Builder(
        builder: (context) =>
            GTextAction('go', onTap: () => GToast.show(context, 'Saved')),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saved'), findsOneWidget);
    await pumpFor(tester, const Duration(seconds: 4));
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('the dialog answers', (tester) async {
    bool? answer;
    await _show(
      tester,
      Builder(
        builder: (context) => GTextAction(
          'go',
          onTap: () async => answer = await showGDialog(
            context,
            title: 'Sure?',
            confirmLabel: 'Yes',
          ),
        ),
      ),
    );
    for (final (button, expected) in [('Yes', true), ('Not now', false)]) {
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(answer, expected);
    }
  });

  testWidgets('the app keeps its state when the strip is hidden', (
    tester,
  ) async {
    Widget strip(bool visible) => MaterialApp(
      home: DemoStrip(
        role: ShellRole.customer,
        onRole: _nothing,
        onSettings: _nothing,
        visible: visible,
        child: const Scaffold(body: GField(label: 'Name')),
      ),
    );
    await tester.pumpWidget(strip(true));
    await tester.enterText(find.byType(GField), 'Luca');
    await tester.pumpWidget(strip(false));
    expect(find.text('Luca'), findsOneWidget);
    expect(find.text('Courier'), findsNothing);
  });

  testWidgets('shell widgets call back', (tester) async {
    final picked = <Object>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RolePicker(lang: Lang.en, onLang: picked.add, onPick: picked.add),
      ),
    );
    await tester.tap(find.text('DE'));
    await tester.tap(find.text('Run a restaurant'));
    expect(picked, [Lang.de, ShellRole.restaurant]);

    var resets = 0;
    picked.clear();
    await _show(
      tester,
      DemoControls(
        autopilot: true,
        onAutopilot: picked.add,
        speed: 12,
        onSpeed: picked.add,
        lang: Lang.en,
        onLang: picked.add,
        stripVisible: true,
        onStrip: (_) => picked.add('hide'),
        onReset: () => resets++,
      ),
    );
    await tester.tap(find.text('30x'));
    await tester.tap(find.text('Hide the black strip'));
    await tester.tap(find.text('Play the other roles automatically'));
    expect(picked, [30, 'hide', false]);
    await tester.tap(find.text('Reset the demo'));
    await tester.pumpAndSettle();
    expect(resets, 0);
    await tester.tap(
      find.descendant(
        of: find.byType(GButton),
        matching: find.text('Reset the demo'),
      ),
    );
    await tester.pumpAndSettle();
    expect(resets, 1);
  });
}
