import '../../../ui/kit.dart';

/// A short remark on a soft colour: a wish of the customer, a rule, a refusal.
class NoteBox extends StatelessWidget {
  const NoteBox(
    this.text, {
    super.key,
    this.icon = Icons.info_outline_rounded,
    this.tone = GTone.neutral,
    this.style,
  });

  final String text;
  final IconData icon;
  final GTone tone;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (fill, ink) = switch (tone) {
      GTone.waiting => (p.waitSoft, p.text),
      GTone.bad => (p.badSoft, p.bad),
      GTone.good => (p.goodSoft, p.good),
      GTone.info => (p.accentSoft, p.text),
      GTone.strong => (p.surface, p.text),
      GTone.neutral => (p.fill, p.text),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: fill, borderRadius: const BorderRadius.all(Radius.circular(12))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: (style ?? GText.small).copyWith(color: ink)),
          ),
        ],
      ),
    );
  }
}
