import '../../../core/format.dart';
import '../../../ui/kit.dart';

/// Content of the sheet behind the settings icon of the strip. Open it with
/// `showGSheet(context, title: ..., padding: EdgeInsets.zero, builder: ...)`.
class DemoControls extends StatelessWidget {
  const DemoControls({
    super.key,
    required this.autopilot,
    required this.onAutopilot,
    required this.speed,
    required this.onSpeed,
    required this.lang,
    required this.onLang,
    required this.stripVisible,
    required this.onStrip,
    required this.onReset,
  });

  static const speeds = [1, 12, 30];

  final bool autopilot;
  final ValueChanged<bool> onAutopilot;

  /// 1, 12 or 30.
  final int speed;
  final ValueChanged<int> onSpeed;
  final Lang lang;
  final ValueChanged<Lang> onLang;
  final bool stripVisible;
  final ValueChanged<bool> onStrip;

  /// Asked for confirmation here already.
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GSwitchRow(
          title: context.tr(
            'Play the other roles automatically',
            'Die anderen Rollen automatisch spielen',
          ),
          subtitle: context.tr(
            'Off: you switch sides and do every step yourself.',
            'Aus: Du wechselst die Seite und machst jeden Schritt selbst.',
          ),
          value: autopilot,
          onChanged: onAutopilot,
        ),
        _Choice(
          title: context.tr(
            'Speed of cooking and riding',
            'Tempo beim Kochen und Fahren',
          ),
          child: GSegmented<int>(
            value: speed,
            onChanged: onSpeed,
            segments: [for (final s in speeds) GSegment(s, '${s}x')],
          ),
        ),
        _Choice(
          title: context.tr('Language', 'Sprache'),
          child: GSegmented<Lang>(
            value: lang,
            onChanged: onLang,
            segments: const [
              GSegment(Lang.en, 'English'),
              GSegment(Lang.de, 'Deutsch'),
            ],
          ),
        ),
        const SizedBox(height: GSpace.l),
        GRowGroup(
          indent: 58,
          children: [
            GRow(
              icon: stripVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              title: stripVisible
                  ? context.tr('Hide the black strip', 'Schwarze Leiste ausblenden')
                  : context.tr('Show the black strip', 'Schwarze Leiste einblenden'),
              subtitle: stripVisible
                  ? context.tr('It comes back from your profile', 'Im Profil kommt sie zurück')
                  : null,
              trailing: const SizedBox.shrink(),
              onTap: () => onStrip(!stripVisible),
            ),
            GRow(
              icon: Icons.restart_alt_rounded,
              title: context.tr('Reset the demo', 'Demo zurücksetzen'),
              danger: true,
              onTap: () async {
                final sure = await showGDialog(
                  context,
                  title: context.tr('Reset the demo?', 'Demo zurücksetzen?'),
                  message: context.tr(
                    'All orders and the basket are deleted.',
                    'Alle Bestellungen und der Warenkorb werden gelöscht.',
                  ),
                  confirmLabel: context.tr(
                    'Reset the demo',
                    'Demo zurücksetzen',
                  ),
                  danger: true,
                );
                if (sure) onReset();
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: GText.smallStrong),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
