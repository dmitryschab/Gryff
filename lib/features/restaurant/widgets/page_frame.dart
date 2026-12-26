import '../../../core/format.dart';
import '../../../ui/kit.dart';

/// A page on top of the tabs: back button, title, content no wider than a hand.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GColors.mist,
    body: Column(
      children: [
        ColoredBox(
          color: GColors.paper,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
              child: Row(
                children: [
                  const BackAction(),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(header: true, child: Text(title, style: GText.heading)),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              for (final child in children)
                Center(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: child),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class BackAction extends StatelessWidget {
  const BackAction({super.key, this.kind = GIconButtonKind.plain});

  final GIconButtonKind kind;

  @override
  Widget build(BuildContext context) => GIconButton(
    Icons.arrow_back_rounded,
    label: context.tr('Back', 'Zurück'),
    kind: kind,
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// A white card with rows that run from edge to edge.
class RowCard extends StatelessWidget {
  const RowCard({super.key, required this.children, this.indent = 20});

  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: GSpace.l),
    child: GCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: GRowGroup(indent: indent, children: children),
    ),
  );
}
