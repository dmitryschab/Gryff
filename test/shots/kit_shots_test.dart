import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/format.dart';
import 'package:gryff/features/shell/widgets/demo_controls.dart';
import 'package:gryff/features/shell/widgets/demo_strip.dart';
import 'package:gryff/features/shell/widgets/role_picker.dart';
import 'package:gryff/features/shell/widgets/shell_role.dart';
import 'package:gryff/ui/kit.dart';

import 'harness.dart';

const _plates = ['kiatoria_a', 'kiatoria_b', 'kiatoria_c'];

void main() {
  setUpAll(loadAppFonts);

  const pages = <String, (Widget, double)>{
    'actions': (_Actions(), 1010),
    'rows': (_Rows(), 1190),
    'bits': (_Bits(), 1120),
    'plates': (_Plates(), 1240),
    'progress': (_Progress(), 1010),
  };
  for (final MapEntry(key: name, value: (page, height)) in pages.entries) {
    testWidgets(name, (tester) async {
      await shoot(tester, 'kit_$name', page, size: Size(412, height));
    });
    testWidgets('$name dark', (tester) async {
      await shoot(
        tester,
        'kit_${name}_dark',
        page,
        size: Size(412, height),
        dark: true,
      );
    });
    testWidgets('$name German, narrow, big text', (tester) async {
      await shoot(
        tester,
        'kit_${name}_de_big',
        page,
        size: Size(340, height * 1.35),
        lang: Lang.de,
        textScale: 1.3,
      );
    });
  }

  for (final dark in [false, true]) {
    final suffix = dark ? '_dark' : '';
    testWidgets('sheet$suffix', (tester) async {
      await shoot(
        tester,
        'kit_sheet$suffix',
        const _Openers(),
        dark: dark,
        lang: Lang.de,
        act: () async {
          await tester.tap(find.text('sheet'));
          await pumpFor(tester, const Duration(milliseconds: 500));
        },
      );
    });
    testWidgets('dialog$suffix', (tester) async {
      await shoot(
        tester,
        'kit_dialog$suffix',
        const _Openers(),
        dark: dark,
        act: () async {
          await tester.tap(find.text('dialog'));
          await pumpFor(tester, const Duration(milliseconds: 400));
        },
      );
    });
    testWidgets('toast$suffix', (tester) async {
      await shoot(
        tester,
        'kit_toast$suffix',
        const _Openers(),
        dark: dark,
        act: () async {
          await tester.tap(find.text('toast'));
          await pumpFor(tester, const Duration(milliseconds: 300));
        },
      );
    });
  }

  testWidgets('sheet above the keyboard', (tester) async {
    await shoot(
      tester,
      'kit_sheet_keyboard',
      const _Openers(),
      act: () async {
        await tester.tap(find.text('sheet'));
        await pumpFor(tester, const Duration(milliseconds: 400));
        tester.view.viewInsets = const FakeViewPadding(bottom: 600);
        await pumpFor(tester, const Duration(milliseconds: 400));
      },
    );
  });

  testWidgets('flying plate', (tester) async {
    await shoot(
      tester,
      'kit_flying',
      const _Openers(),
      act: () async {
        await tester.tap(find.text('fly'));
        await tester.pump();
        await pumpFor(tester, const Duration(milliseconds: 300));
      },
    );
    await pumpFor(tester, const Duration(milliseconds: 600));
    expect(find.byType(FlyingPlate), findsNothing);
  });

  testWidgets('raeppli', (tester) async {
    await shoot(
      tester,
      'kit_raeppli_1',
      const _Delivered(),
      settle: const Duration(milliseconds: 350),
    );
    await pumpFor(tester, const Duration(milliseconds: 900));
    await snap(tester, 'kit_raeppli_2');
  });
  testWidgets('raeppli with reduced motion', (tester) async {
    await shoot(
      tester,
      'kit_raeppli_still',
      const _Delivered(),
      reduceMotion: true,
    );
  });

  Widget picker(Lang lang) =>
      RolePicker(lang: lang, onLang: (_) {}, onPick: (_) {});
  testWidgets('role picker', (tester) async {
    await shoot(tester, 'shell_picker', picker(Lang.en));
  });
  testWidgets('role picker German, small phone, big text', (tester) async {
    await shoot(
      tester,
      'shell_picker_de_small',
      picker(Lang.de),
      lang: Lang.de,
      size: const Size(360, 640),
      textScale: 1.3,
    );
  });
  testWidgets('demo strip', (tester) async {
    await shoot(tester, 'shell_strip', const _StripDemo());
  });
  testWidgets('demo strip dark, German, big text', (tester) async {
    await shoot(
      tester,
      'shell_strip_dark',
      const _StripDemo(role: ShellRole.courier),
      dark: true,
      lang: Lang.de,
      size: const Size(360, 700),
      textScale: 1.3,
    );
  });
  testWidgets('demo controls', (tester) async {
    await shoot(
      tester,
      'shell_controls',
      const _Openers(),
      lang: Lang.de,
      act: () async {
        await tester.tap(find.text('controls'));
        await pumpFor(tester, const Duration(milliseconds: 500));
      },
    );
  });
}

void _nothing([Object? _]) {}

class _Page extends StatelessWidget {
  const _Page({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

class _Pad extends StatelessWidget {
  const _Pad(this.child, {this.top = 12});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.fromLTRB(20, top, 20, 0), child: child);
}

class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    return _Page(
      children: [
        _Pad(
          GButton(
            context.tr('Place order', 'Kostenpflichtig bestellen'),
            trailing: chf(48.5),
            onPressed: _nothing,
          ),
        ),
        _Pad(
          GButton(
            context.tr('Picked up', 'Bestellung abgeholt'),
            size: GButtonSize.large,
            icon: Icons.check_rounded,
            onPressed: _nothing,
          ),
        ),
        _Pad(
          Row(
            children: [
              Expanded(
                child: GButton(
                  context.tr('Decline', 'Ablehnen'),
                  kind: GButtonKind.danger,
                  onPressed: _nothing,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GButton(
                  context.tr('Accept', 'Annehmen'),
                  onPressed: _nothing,
                ),
              ),
            ],
          ),
        ),
        _Pad(
          GButton(
            context.tr('Change address', 'Lieferadresse ändern'),
            kind: GButtonKind.soft,
            icon: Icons.place_outlined,
            onPressed: _nothing,
          ),
        ),
        _Pad(
          GButton(
            context.tr('Call restaurant', 'Restaurant anrufen'),
            kind: GButtonKind.outline,
            onPressed: _nothing,
          ),
        ),
        const _Pad(
          GButton('Send to Luca', kind: GButtonKind.dark, onPressed: _nothing),
        ),
        const _Pad(
          Row(
            children: [
              Expanded(
                child: GButton('Place order', busy: true, onPressed: _nothing),
              ),
              SizedBox(width: 12),
              Expanded(child: GButton('Place order', onPressed: null)),
            ],
          ),
        ),
        const _Pad(
          Row(
            children: [
              GIconButton(
                Icons.arrow_back_rounded,
                label: 'Back',
                onPressed: _nothing,
              ),
              SizedBox(width: 8),
              GIconButton(
                Icons.search_rounded,
                label: 'Search',
                kind: GIconButtonKind.soft,
                onPressed: _nothing,
              ),
              SizedBox(width: 8),
              GIconButton(
                Icons.my_location_rounded,
                label: 'My position',
                kind: GIconButtonKind.floating,
                onPressed: _nothing,
              ),
              SizedBox(width: 8),
              GIconButton(
                Icons.notifications_none_rounded,
                label: 'News',
                kind: GIconButtonKind.soft,
                badge: 3,
                onPressed: _nothing,
              ),
            ],
          ),
        ),
        _Pad(
          Wrap(
            spacing: 8,
            children: [
              GChip('Sushi', selected: true, onTap: _nothing),
              GChip('Pizza', selected: false, onTap: _nothing),
              GChip(
                context.tr('Curry', 'Currygerichte'),
                selected: false,
                count: 4,
                onTap: _nothing,
              ),
              GChip.filter(
                context.tr('Vegetarian', 'Vegetarisch'),
                selected: true,
                onTap: _nothing,
              ),
              GChip.filter(
                context.tr('Open now', 'Jetzt geöffnet'),
                icon: Icons.schedule_rounded,
                selected: false,
                onTap: _nothing,
              ),
            ],
          ),
        ),
        _Pad(
          GSegmented<int>(
            value: 0,
            onChanged: _nothing,
            segments: [
              GSegment(
                0,
                context.tr('Delivery', 'Lieferung'),
                icon: Icons.pedal_bike_rounded,
              ),
              GSegment(
                1,
                context.tr('Pickup', 'Selbstabholung'),
                icon: Icons.storefront_rounded,
              ),
            ],
          ),
        ),
        _Pad(
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              const QuantityStepper(value: 2, onChanged: _nothing),
              const QuantityStepper(value: 1, onChanged: _nothing),
              const QuantityStepper(
                value: 1,
                onChanged: _nothing,
                onRemove: _nothing,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows();

  @override
  Widget build(BuildContext context) {
    return _Page(
      children: [
        _Pad(
          GField(
            label: context.tr('Delivery address', 'Lieferadresse'),
            hint: context.tr('Street and number', 'Strasse und Hausnummer'),
            icon: Icons.place_outlined,
          ),
        ),
        _Pad(
          GField(
            label: context.tr('House number', 'Hausnummer'),
            initialValue: 'Erlenstrasse',
            error: context.tr(
              'Add a house number so the courier finds you.',
              'Ergänze die Hausnummer, damit dich der Kurier findet.',
            ),
          ),
        ),
        const SizedBox(height: 8),
        GSwitchRow(
          title: context.tr('Accept orders', 'Bestellungen annehmen'),
          subtitle: context.tr(
            'Customers see that you are open',
            'Die Kundschaft sieht, dass du offen hast',
          ),
          icon: Icons.storefront_rounded,
          value: true,
          onChanged: _nothing,
        ),
        GSwitchRow(
          title: context.tr('Cutlery', 'Besteck'),
          value: false,
          onChanged: _nothing,
        ),
        SectionHeader(
          context.tr('Size', 'Grösse'),
          subtitle: context.tr('Choose one', 'Wähle eine'),
        ),
        GRowGroup(
          children: [
            GRadioRow(
              title: context.tr('6 pieces', '6 Stück'),
              selected: false,
              onTap: _nothing,
            ),
            GRadioRow(
              title: context.tr('12 pieces', '12 Stück'),
              selected: true,
              price: 9.5,
              onTap: _nothing,
            ),
          ],
        ),
        SectionHeader(
          context.tr('Extras', 'Extras'),
          action: context.tr('Clear', 'Zurücksetzen'),
          onAction: _nothing,
        ),
        GRowGroup(
          children: [
            GCheckRow(
              title: context.tr('Ginger', 'Ingwer'),
              value: true,
              onChanged: _nothing,
            ),
            GCheckRow(
              title: context.tr('Spicy mayonnaise', 'Scharfe Mayonnaise'),
              subtitle: context.tr('Contains egg', 'Enthält Ei'),
              price: 1.5,
              value: false,
              onChanged: _nothing,
            ),
            GCheckRow(
              title: context.tr('Wasabi', 'Wasabi'),
              price: 1,
              value: false,
              onChanged: null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        GRowGroup(
          indent: 58,
          children: [
            GRow(
              icon: Icons.credit_card_rounded,
              title: context.tr('Payment', 'Zahlungsart'),
              value: 'TWINT',
              onTap: _nothing,
            ),
            GRow(
              icon: Icons.schedule_rounded,
              title: context.tr('Opening hours', 'Öffnungszeiten'),
              value: '11:30-14:00, 17:30-22:00',
            ),
            GRow(
              icon: Icons.delete_outline_rounded,
              title: context.tr('Cancel order', 'Bestellung stornieren'),
              danger: true,
              onTap: _nothing,
            ),
          ],
        ),
      ],
    );
  }
}

class _Bits extends StatelessWidget {
  const _Bits();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _Page(
      children: [
        _Pad(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Arrives in 12 min', 'Ankunft in 12 Min.'),
                style: GText.display,
              ),
              const SizedBox(height: 4),
              Text(
                context.tr('Your orders', 'Deine Bestellungen'),
                style: GText.title,
              ),
              const Text('Heading', style: GText.heading),
              const Text('Subheading', style: GText.subheading),
              Text(
                'Body with some words of text',
                style: GText.body.secondary(context),
              ),
              const Text('Small text', style: GText.small),
            ],
          ),
        ),
        _Pad(
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusTag(context.tr('New', 'Neu'), tone: GTone.info),
              StatusTag(
                context.tr('Waiting', 'Wartet auf Antwort'),
                tone: GTone.waiting,
                icon: Icons.schedule_rounded,
              ),
              StatusTag(context.tr('Ready', 'Abholbereit'), tone: GTone.good),
              StatusTag(context.tr('Sold out', 'Ausverkauft'), tone: GTone.bad),
              StatusTag(context.tr('Closed', 'Geschlossen')),
              const StatusTag('18+', tone: GTone.strong),
            ],
          ),
        ),
        _Pad(
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Rating(4.8, count: 172),
              InfoBit(Icons.schedule_rounded, context.tr('25 min', '25 Min.')),
              InfoBit(Icons.pedal_bike_rounded, chf(3.9)),
              const InfoBit(Icons.place_outlined, '850 m'),
            ],
          ),
        ),
        const _Pad(
          Wrap(
            spacing: 24,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [Price(16.5), Price(12, was: 15.5), Price.big(1284.4)],
          ),
        ),
        const _Pad(
          top: 16,
          Wrap(
            spacing: 14,
            children: [
              PersonBadge('Luca Meier', vehicle: 'ebike'),
              PersonBadge(
                'Amina Yılmaz',
                vehicle: 'scooter',
                color: GColors.matcha,
              ),
              PersonBadge('Noé', color: GColors.rose),
              PersonBadge(
                'Jan Keller',
                vehicle: 'car',
                color: GColors.peach,
                size: 72,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          color: p.isDark ? null : GColors.mist,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              GCard(
                onTap: _nothing,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('Order 128', 'Bestellung 128'),
                            style: GText.subheading,
                          ),
                        ),
                        StatusTag(context.tr('New', 'Neu'), tone: GTone.info),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr('2 dishes', '2 Gerichte'),
                      style: GText.small.secondary(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const GCard(
                selected: true,
                child: GRow(
                  padding: EdgeInsets.zero,
                  lead: PersonBadge('Luca Meier', vehicle: 'ebike'),
                  title: 'Luca Meier',
                  subtitle: 'E-Bike',
                ),
              ),
              const SizedBox(height: 12),
              GCard(
                child: MiniBars(
                  values: const [412, 388, 0, 505, 760, 1284, 640],
                  labels: context.tr('Mo', 'Mo') == 'Mo'
                      ? const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su']
                      : const [],
                  semanticLabel: 'Turnover',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Plates extends StatelessWidget {
  const _Plates();

  @override
  Widget build(BuildContext context) {
    return _Page(
      children: [
        const PlateStage(
          color: GColors.salmon,
          plates: _plates,
          layout: PlateLayout.corner,
          height: 220,
          radius: BorderRadius.zero,
        ),
        _Pad(
          PlateStage(
            color: GColors.mint,
            plates: _plates,
            child: Align(
              alignment: Alignment.topLeft,
              child: StatusTag(
                context.tr('New here', 'Neu hier'),
                tone: GTone.strong,
              ),
            ),
          ),
        ),
        const _Pad(
          PlateStage(
            color: GColors.lilac,
            plates: _plates,
            layout: PlateLayout.scattered,
          ),
        ),
        _Pad(
          Row(
            children: [
              for (final (color, layout) in const [
                (GColors.butter, PlateLayout.hero),
                (GColors.sky, PlateLayout.row),
              ]) ...[
                Expanded(
                  child: PlateStage(
                    color: color,
                    plates: _plates.take(2).toList(),
                    layout: layout,
                    height: 130,
                  ),
                ),
                if (color == GColors.butter) const SizedBox(width: 12),
              ],
            ],
          ),
        ),
        const _Pad(
          Row(
            children: [
              PlateImage('kiatoria_a', size: 96),
              SizedBox(width: 16),
              PlateImage('not_there', size: 96),
              SizedBox(width: 16),
              PlateImage(null, size: 56),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: EmptyState(
            icon: Icons.receipt_long_rounded,
            message: context.tr(
              'Your first order will show up here.',
              'Hier erscheint deine erste Bestellung.',
            ),
            actionLabel: context.tr('Find a restaurant', 'Restaurant finden'),
            onAction: _nothing,
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    final stages = [
      GStage(context.tr('Sent', 'Gesendet'), Icons.receipt_long_rounded),
      GStage(
        context.tr('Being prepared', 'Wird zubereitet'),
        Icons.soup_kitchen_rounded,
      ),
      GStage(context.tr('On the way', 'Unterwegs'), Icons.pedal_bike_rounded),
      GStage(context.tr('With you', 'Bei dir'), Icons.home_rounded),
    ];
    final now = DateTime.now();
    const total = Duration(seconds: 30);
    return _Page(
      children: [
        _Pad(StageTrack(stages: stages, current: 0)),
        _Pad(top: 20, StageTrack(stages: stages, current: 1)),
        _Pad(top: 20, StageTrack(stages: stages.sublist(1), current: 3)),
        _Pad(
          top: 20,
          Wrap(
            spacing: 14,
            children: [
              for (final s in [28, 9, 4])
                CountdownRing(
                  total: total,
                  deadline: now.add(Duration(seconds: s)),
                ),
            ],
          ),
        ),
        _Pad(
          top: 20,
          SwipeAction(
            label: context.tr('Swipe when delivered', 'Zugestellt? Wischen'),
            onConfirmed: _nothing,
          ),
        ),
        _Pad(
          top: 20,
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              const MapPill('8 min', icon: Icons.pedal_bike_rounded),
              const MapPill('Clarastrasse', color: GColors.cobalt),
              const MapPill('1.2 km', color: GColors.gold),
            ],
          ),
        ),
        _Pad(
          top: 20,
          MapCard(
            child: GRow(
              padding: EdgeInsets.zero,
              lead: const PersonBadge('Luca Meier', vehicle: 'ebike'),
              title: 'Luca Meier',
              subtitle: context.tr('Brings your food', 'Bringt dein Essen'),
              trailing: const GIconButton(
                Icons.call_rounded,
                label: 'Call',
                kind: GIconButtonKind.soft,
                onPressed: _nothing,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        MapPanel(
          child: GButton(
            context.tr('Start navigation', 'Navigation starten'),
            onPressed: _nothing,
          ),
        ),
        GBottomBar(
          index: 1,
          onChanged: _nothing,
          items: [
            GBarItem(
              context.tr('Orders', 'Bestellungen'),
              Icons.receipt_long_outlined,
              badge: 12,
            ),
            GBarItem(
              context.tr('Menu', 'Speisekarte'),
              Icons.menu_book_outlined,
              activeIcon: Icons.menu_book_rounded,
            ),
            GBarItem(
              context.tr('Couriers', 'Kurierteam'),
              Icons.pedal_bike_rounded,
            ),
            GBarItem(
              context.tr('Numbers', 'Auswertung'),
              Icons.bar_chart_rounded,
            ),
            GBarItem(
              context.tr('Settings', 'Einstellungen'),
              Icons.storefront_outlined,
            ),
          ],
        ),
      ],
    );
  }
}

class _Openers extends StatelessWidget {
  const _Openers();

  @override
  Widget build(BuildContext context) {
    final from = GlobalKey();
    final to = GlobalKey();
    return Scaffold(
      bottomNavigationBar: GBottomBar(
        index: 0,
        onChanged: _nothing,
        items: const [
          GBarItem(
            'Discover',
            Icons.explore_outlined,
            activeIcon: Icons.explore_rounded,
          ),
          GBarItem('Orders', Icons.receipt_long_outlined, badge: 1),
          GBarItem('Me', Icons.person_outline_rounded),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Wrap(
              children: [
                GTextAction(
                  'sheet',
                  onTap: () => showGSheet<void>(
                    context,
                    title: context.tr('Salmon rolls', 'Lachsrollen'),
                    builder: (context) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Eight pieces with avocado and sesame.',
                            'Acht Stück mit Avocado und Sesam.',
                          ),
                          style: GText.body.secondary(context),
                        ),
                        for (var i = 0; i < 4; i++)
                          GCheckRow(
                            padding: EdgeInsets.zero,
                            title: 'Extra ${i + 1}',
                            price: i + 0.5,
                            value: i == 1,
                            onChanged: _nothing,
                          ),
                        const SizedBox(height: 12),
                        GField(
                          label: context.tr('Note', 'Bemerkung'),
                          hint: context.tr('No wasabi', 'Ohne Wasabi'),
                        ),
                      ],
                    ),
                    footer: (context) => GButton(
                      context.tr('Add to basket', 'In den Warenkorb'),
                      trailing: chf(18),
                      onPressed: _nothing,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GTextAction(
                  'dialog',
                  onTap: () => showGDialog(
                    context,
                    title: 'Cancel this order?',
                    message: 'The kitchen has not started yet, so it is free.',
                    confirmLabel: 'Cancel order',
                    cancelLabel: 'Keep order',
                    danger: true,
                  ),
                ),
                const SizedBox(width: 12),
                GTextAction(
                  'toast',
                  onTap: () => GToast.show(
                    context,
                    'Salmon rolls are out of your basket.',
                    icon: Icons.delete_outline_rounded,
                    actionLabel: 'Undo',
                    bottom: 164,
                  ),
                ),
                const SizedBox(width: 12),
                GTextAction(
                  'controls',
                  onTap: () => showGSheet<void>(
                    context,
                    title: context.tr('Demo', 'Demo'),
                    padding: const EdgeInsets.only(bottom: 12),
                    builder: (context) => DemoControls(
                      autopilot: true,
                      onAutopilot: _nothing,
                      speed: 12,
                      onSpeed: _nothing,
                      lang: LangScope.of(context),
                      onLang: _nothing,
                      stripVisible: true,
                      onStrip: (_) {},
                      onReset: _nothing,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GTextAction(
                  'fly',
                  onTap: () => FlyingPlate.launch(
                    context,
                    image: _plates.first,
                    from: globalRectOf(from.currentContext!),
                    to: globalRectOf(to.currentContext!),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: PlateImage(_plates.first, key: from, size: 140),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(20),
              child: GButton(
                'View basket',
                key: to,
                trailing: chf(33),
                onPressed: _nothing,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Delivered extends StatelessWidget {
  const _Delivered();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: RaeppliBurst(
        child: Center(child: Text('Enjoy your meal', style: GText.display)),
      ),
    );
  }
}

class _StripDemo extends StatelessWidget {
  const _StripDemo({this.role = ShellRole.customer});

  final ShellRole role;

  @override
  Widget build(BuildContext context) {
    return DemoStrip(
      role: role,
      onRole: _nothing,
      onSettings: _nothing,
      waiting: const {ShellRole.restaurant: 2, ShellRole.customer: 1},
      child: Scaffold(
        appBar: AppBar(title: Text(context.tr('Discover', 'Entdecken'))),
        body: const Column(
          children: [_Pad(PlateStage(color: GColors.aqua, plates: _plates))],
        ),
      ),
    );
  }
}
