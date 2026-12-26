import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Wraps text between words as usual, but never inside a word: when the
/// longest word is wider than the space, the text gets smaller instead.
/// For headlines and buttons with long German words.
class FitWords extends SingleChildRenderObjectWidget {
  const FitWords({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFitWords();
}

class _RenderFitWords extends RenderProxyBox {
  double _scale = 1;

  (double, BoxConstraints) _fit(BoxConstraints box) {
    if (!box.hasBoundedWidth || box.maxWidth == 0) return (1, box);
    final word = child!.getMinIntrinsicWidth(double.infinity).ceilToDouble();
    if (word <= box.maxWidth) return (1, box);
    return (box.maxWidth / word, BoxConstraints(maxWidth: word));
  }

  @override
  void performLayout() {
    final (scale, inner) = _fit(constraints);
    _scale = scale;
    child!.layout(inner, parentUsesSize: true);
    size = constraints.constrain(child!.size * scale);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final (scale, inner) = _fit(constraints);
    return constraints.constrain(child!.getDryLayout(inner) * scale);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  double _heightFor(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final distance = child!.getDistanceToActualBaseline(baseline);
    return distance == null ? null : distance * _scale;
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final (scale, inner) = _fit(constraints);
    final distance = child!.getDryBaseline(inner, baseline);
    return distance == null ? null : distance * scale;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child!.hitTest(result, position: position / _scale);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.scaleByDouble(_scale, _scale, 1, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.diagonal3Values(_scale, _scale, 1),
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}
