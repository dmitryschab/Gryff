import 'dart:math' as math;

import '../theme.dart';
import 'material.dart';

/// Seven days as bars with their values on top. Starts at zero, one colour,
/// today stands out.
class MiniBars extends StatelessWidget {
  const MiniBars({
    super.key,
    required this.values,
    required this.labels,
    this.highlight,
    this.height = 132,
    this.format,
    this.semanticLabel,
  }) : assert(values.length == labels.length);

  final List<num> values;

  /// Short names of the days.
  final List<String> labels;

  /// Index of the strong bar, default the last one.
  final int? highlight;

  /// Height of the bars with their values, without the day names.
  final double height;

  /// Default: whole numbers.
  final String Function(num value)? format;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final top = values.fold<num>(0, math.max);
    final strong = highlight ?? values.length - 1;
    String text(num v) => format?.call(v) ?? '${v.round()}';
    return Semantics(
      label: [
        ?semanticLabel,
        for (final (i, v) in values.indexed) '${labels[i]} ${text(v)}',
      ].join(', '),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, v) in values.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: height,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              text(v),
                              style: GText.label.copyWith(
                                color: i == strong ? p.text : p.secondary,
                                fontWeight: i == strong
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: top == 0
                                ? 2
                                : math.max(2, (height - 28) * v / top),
                            decoration: BoxDecoration(
                              color: i == strong ? p.accent : p.accentPale,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labels[i],
                        style: GText.label.copyWith(
                          color: i == strong ? p.text : p.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
