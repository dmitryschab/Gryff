import 'package:flutter/services.dart';

import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../parts/marks.dart';
import '../parts/words.dart';

/// "Arben works for City Cars", in the colour of the employer.
class EmployerCard extends StatelessWidget {
  const EmployerCard({super.key, required this.courier, required this.onTap});

  final Courier courier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    return GCard(
      color: employerColor(store, courier),
      padding: const EdgeInsets.all(GSpace.side),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FitWords(
            child: Text(
              context.tr(
                '${courier.name} works for ${store.employerOf(courier)}',
                '${courier.name} arbeitet für ${store.employerOf(courier)}',
              ),
              style: GText.display.onPlate,
            ),
          ),
          const SizedBox(height: GSpace.xl),
          Row(
            children: [
              Icon(vehicleIcon(courier.vehicle.name), color: GColors.ink, size: 28),
              const SizedBox(width: GSpace.s),
              Expanded(child: Text(courier.vehicle.label(context), style: GText.subheading.onPlate)),
              Text(context.tr('Show', 'Zeigen'), style: GText.bodyStrong.onPlate),
              const Icon(Icons.chevron_right_rounded, color: GColors.ink),
            ],
          ),
        ],
      ),
    );
  }
}

/// The same card as a whole screen, to hold out at a control.
class ControlPage extends StatelessWidget {
  const ControlPage({super.key, required this.courier});

  final Courier courier;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final company = store.partner(courier.partnerId);
    final contact = company?.phone ?? store.restaurant(courier.restaurantId!).address;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Theme(
        data: gryffTheme(),
        child: Scaffold(
          backgroundColor: employerColor(store, courier),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(GSpace.s),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: GIconButton(
                          Icons.close_rounded,
                          label: MaterialLocalizations.of(context).closeButtonLabel,
                          color: GColors.ink,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Portrait(courier),
                            const SizedBox(height: GSpace.xxl),
                            FitWords(
                              child: Text(courier.name, style: RoadText.large.onPlate.copyWith(fontSize: 68)),
                            ),
                            const SizedBox(height: GSpace.s),
                            Text(
                              context.tr(
                                'works for ${store.employerOf(courier)}',
                                'arbeitet für ${store.employerOf(courier)}',
                              ),
                              style: GText.title.onPlate,
                            ),
                            const SizedBox(height: GSpace.xxl),
                            _Line(
                              context.tr('Employer', 'Arbeitgeber'),
                              '${store.employerOf(courier)}\n$contact',
                            ),
                            _Line(context.tr('Vehicle', 'Fahrzeug'), courier.vehicle.label(context)),
                            _Line(
                              context.tr('Documents', 'Dokumente'),
                              context.tr('Checked by the employer', 'Vom Arbeitgeber geprüft'),
                            ),
                            Beat(
                              builder: (context, now) => _Line(
                                context.tr('Now', 'Jetzt'),
                                '${dateLabel(now)}, ${clock(now)}:${now.second.toString().padLeft(2, '0')}',
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _Portrait extends StatelessWidget {
  const _Portrait(this.courier);

  final Courier courier;

  @override
  Widget build(BuildContext context) => Container(
    width: 168,
    height: 168,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: GColors.ink, shape: BoxShape.circle),
    child: Text(
      courier.initials,
      textScaler: TextScaler.noScaling,
      style: RoadText.large.onInk.copyWith(fontSize: 80),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: GSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GText.small.onPlate),
          Text(
            value,
            style: GText.heading.copyWith(
              color: GColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    ),
  );
}
