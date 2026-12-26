import '../../../core/brand.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../ui/kit.dart';

class _Document {
  const _Document(this.icon, this.name, this.until);

  final IconData icon;
  final Txt name;

  /// Sample date, `null` when it does not run out.
  final String? until;
}

/// Papers the employer has checked. Sample data.
class DocumentList extends StatelessWidget {
  const DocumentList({super.key, required this.courier, required this.employer});

  final Courier courier;
  final String employer;

  @override
  Widget build(BuildContext context) {
    final documents = [
      const _Document(Icons.badge_outlined, Txt('ID', 'Ausweis'), '03.2031'),
      const _Document(Icons.work_outline_rounded, Txt('Work permit', 'Arbeitsbewilligung'), '09.2028'),
      if (courier.vehicle.isMotor)
        const _Document(Icons.directions_car_outlined, Txt('Driving licence', 'Führerausweis'), '05.2034'),
      const _Document(Icons.clean_hands_outlined, Txt('Hygiene briefing', 'Hygiene-Schulung'), null),
    ];
    return GRowGroup(
      indent: 58,
      children: [
        for (final d in documents)
          GRow(
            icon: d.icon,
            title: d.name.of(context),
            subtitle: _state(context, d),
            trailing: StatusTag(
              context.tr('Checked', 'Geprüft'),
              tone: GTone.good,
              icon: Icons.check_rounded,
            ),
            onTap: () => _open(context, d),
          ),
      ],
    );
  }

  String _state(BuildContext context, _Document d) => d.until == null
      ? context.tr('Done', 'Abgeschlossen')
      : context.tr('Valid until ${d.until}', 'Gültig bis ${d.until}');

  void _open(BuildContext context, _Document d) => showGSheet<void>(
    context,
    title: d.name.of(context),
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_state(context, d), style: GText.heading),
        const SizedBox(height: GSpace.s),
        Text(
          context.tr(
            '$employer has checked the original and keeps the copy. ${Brand.name} only stores that it is valid. If something changes, tell $employer.',
            '$employer hat das Original geprüft und bewahrt die Kopie auf. ${Brand.name} speichert nur, dass es gültig ist. Wenn sich etwas ändert, sag es $employer.',
          ),
          style: GText.body.copyWith(color: context.palette.secondary),
        ),
      ],
    ),
    footer: (context) => GButton(
      context.tr('Close', 'Schliessen'),
      size: GButtonSize.large,
      onPressed: () => Navigator.of(context).pop(),
    ),
  );
}
