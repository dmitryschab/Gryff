import '../../../core/brand.dart';
import '../../../core/format.dart';
import '../../../ui/kit.dart';

/// Stands in for everything that leaves the app: calls, printing, sharing.
/// Says what would happen there.
Future<void> showOutside(
  BuildContext context, {
  required String title,
  required String message,
  required IconData icon,
  String? value,
}) => showGSheet<void>(
  context,
  title: title,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (value != null) ...[
        Row(
          children: [
            Icon(icon, size: 26),
            const SizedBox(width: GSpace.m),
            Expanded(child: SelectableText(value, style: GText.heading)),
          ],
        ),
        const SizedBox(height: GSpace.l),
      ],
      Text(message, style: GText.body),
      const SizedBox(height: GSpace.s),
      Text(
        context.tr(
          'This is the demo of ${Brand.name}, so nothing leaves the app.',
          'Das ist die Demo von ${Brand.name}, darum verlässt nichts die App.',
        ),
        style: GText.small.secondary(context),
      ),
    ],
  ),
  footer: (context) => GButton(
    context.tr('Got it', 'Alles klar'),
    kind: GButtonKind.soft,
    onPressed: () => Navigator.of(context).pop(),
  ),
);

Future<void> showCall(BuildContext context, {required String name, required String phone}) => showOutside(
  context,
  title: context.tr('Call $name', '$name anrufen'),
  icon: Icons.call_rounded,
  value: phone,
  message: context.tr('In the finished app your phone dials this number.', 'In der fertigen App wählt dein Telefon diese Nummer.'),
);
