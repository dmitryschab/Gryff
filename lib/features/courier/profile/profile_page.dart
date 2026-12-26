import '../../../core/beat.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../shell/demo_settings.dart';
import '../hours_page.dart';
import '../parts/courier_page.dart';
import '../parts/words.dart';
import 'documents.dart';
import 'employer_card.dart';
import 'visibility_page.dart';
import 'who_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final me = store.me;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return CourierPage(
      title: context.tr('Your profile', 'Dein Profil'),
      children: [
        Padding(
          padding: GSpace.page,
          child: EmployerCard(
            courier: me,
            onTap: () => open(ControlPage(courier: me)),
          ),
        ),
        SectionHeader(context.tr('Hours', 'Stunden')),
        Beat(
          builder: (context, now) => Padding(
            padding: GSpace.page,
            child: _HoursCard(courier: me, week: store.workWeek(me), onTap: () => open(const HoursPage())),
          ),
        ),
        SectionHeader(
          context.tr('Documents', 'Dokumente'),
          subtitle: context.tr('Sample data for the demo', 'Beispieldaten für die Demo'),
        ),
        DocumentList(courier: me, employer: store.employerOf(me)),
        SectionHeader(context.tr('Settings', 'Einstellungen')),
        GRowGroup(
          indent: 58,
          children: [
            GRow(
              icon: Icons.visibility_outlined,
              title: context.tr('What others can see about me', 'Was andere über mich sehen'),
              onTap: () => open(const VisibilityPage()),
            ),
            const LanguageRow(),
            const DemoRows(),
          ],
        ),
      ],
    );
  }
}

/// Shared with the desk of a partner company.
class LanguageRow extends StatelessWidget {
  const LanguageRow({super.key});

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    return GRow(
      icon: Icons.translate_rounded,
      title: context.tr('Language', 'Sprache'),
      trailing: SizedBox(
        width: 132,
        child: GSegmented<Lang>(
          value: store.lang,
          onChanged: (value) => store.update(() => store.lang = value),
          segments: const [GSegment(Lang.en, 'EN'), GSegment(Lang.de, 'DE')],
        ),
      ),
    );
  }
}

class DemoRows extends StatelessWidget {
  const DemoRows({super.key});

  @override
  Widget build(BuildContext context) => GRowGroup(
    indent: 58,
    children: [
      GRow(
        icon: Icons.switch_account_outlined,
        title: context.tr('Demo: be somebody else', 'Demo: jemand anders sein'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WhoPage())),
      ),
      GRow(
        icon: Icons.tune_rounded,
        title: context.tr('Demo settings', 'Demo-Einstellungen'),
        onTap: () => openDemoSettings(context),
      ),
    ],
  );
}

class _HoursCard extends StatelessWidget {
  const _HoursCard({required this.courier, required this.week, required this.onTap});

  final Courier courier;
  final List<DayWork> week;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = week.last.worked;
    final all = week.fold(Duration.zero, (sum, d) => sum + d.worked);
    Widget number(String label, Duration d) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GText.small.copyWith(color: p.secondary)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(hoursLabel(context, d), style: GText.heading),
        ),
      ],
    );
    return GCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: number(context.tr('Today', 'Heute'), today)),
              const SizedBox(width: GSpace.m),
              Expanded(child: number(context.tr('Last 7 days', 'Letzte 7 Tage'), all)),
              Icon(Icons.chevron_right_rounded, color: p.secondary),
            ],
          ),
          if (courier.vehicle.isCar) ...[const SizedBox(height: 14), DriveLimitBar(today)],
          const SizedBox(height: 14),
          Text(
            courier.vehicle.isCar
                ? context.tr(
                    'At most 9 hours of driving a day, then at least 11 hours of rest.',
                    'Höchstens 9 Stunden Lenkzeit am Tag, danach mindestens 11 Stunden Ruhe.',
                  )
                : context.tr(
                    'After your day at least 11 hours of rest.',
                    'Nach deinem Tag mindestens 11 Stunden Ruhe.',
                  ),
            style: GText.small.copyWith(color: p.secondary),
          ),
        ],
      ),
    );
  }
}

/// Hours on duty against the nine hours a driver may drive a day.
class DriveLimitBar extends StatelessWidget {
  const DriveLimitBar(this.worked, {super.key});

  static const limit = Duration(hours: 9);

  final Duration worked;

  @override
  Widget build(BuildContext context) {
    final share = (worked.inMinutes / limit.inMinutes).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(GRadius.round),
      child: LinearProgressIndicator(
        value: share,
        minHeight: 6,
        color: share > 0.85 ? GColors.gold : context.palette.accent,
        backgroundColor: context.palette.fill,
      ),
    );
  }
}
