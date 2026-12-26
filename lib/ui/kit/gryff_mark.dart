import 'package:flutter/widgets.dart';

import '../theme.dart';

/// The Gryff mark: a G that is also the head of a griffin.
///
/// [size] is the side of its square, which includes a little air. Without a
/// [color] it takes the text colour of the current role.
class GryffMark extends StatelessWidget {
  const GryffMark({super.key, this.size = 48, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Gryff',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          color ?? context.palette.text,
          const Rect.fromLTWH(0, 0, _grid, _grid),
        ),
      ),
    );
  }
}

/// The mark and the name on one line, [height] high from ear to y.
///
/// The plate of the mark is as high as the capital G and stands on the same
/// line; the ear sticks out above it.
class GryffWordmark extends StatelessWidget {
  const GryffWordmark({super.key, this.height = 32, this.color});

  final double height;
  final Color? color;

  // ArchivoWide 900, in parts of the font size.
  static const _capHeight = 0.686;
  static const _descender = 0.21;

  static const _unit = _capHeight / _plateHeight;
  static const _above = (_plateBottom - _inkTop) * _unit;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.palette.text;
    final em = height / (_above + _descender);
    return Semantics(
      label: 'Gryff',
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          textDirection: TextDirection.ltr,
          children: [
            Baseline(
              baseline: _above * em,
              baselineType: TextBaseline.alphabetic,
              child: CustomPaint(
                size: Size((_inkRight - _inkLeft) * _unit * em, _above * em),
                painter: _MarkPainter(
                  ink,
                  const Rect.fromLTRB(
                    _inkLeft,
                    _inkTop,
                    _inkRight,
                    _plateBottom,
                  ),
                ),
              ),
            ),
            SizedBox(width: em * 0.09),
            Text(
              'Gryff',
              textScaler: TextScaler.noScaling,
              textDirection: TextDirection.ltr,
              softWrap: false,
              style: TextStyle(
                inherit: false,
                fontFamily: 'ArchivoWide',
                fontWeight: FontWeight.w900,
                fontSize: em,
                height: 1,
                letterSpacing: em * -0.015,
                textBaseline: TextBaseline.alphabetic,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// The drawing. Its numbers come from tool/brand/mark.py: change them there,
// run tool/brand/build_brand.py and copy the path here.
const double _grid = 240;
const double _inkLeft = 16, _inkTop = 14, _inkRight = 221;
const double _plateHeight = 176, _plateBottom = 227;

final Path _mark = Path()
  // Ear.
  ..moveTo(27.03, 96.34)
  ..lineTo(40, 14)
  ..lineTo(84.2, 53.26)
  // Upper stroke of the G, down to the brow.
  ..arcToPoint(const Offset(180.21, 95), radius: const Radius.circular(88))
  ..lineTo(108.14, 88.19)
  // Inside of the G.
  ..arcToPoint(
    const Offset(104, 176),
    radius: const Radius.circular(44),
    largeArc: true,
    clockwise: false,
  )
  // Cross bar and beak.
  ..lineTo(104, 151)
  ..lineTo(178, 151)
  ..arcToPoint(const Offset(218, 224), radius: const Radius.elliptical(46, 54))
  ..arcToPoint(
    const Offset(175.19, 190.73),
    radius: const Radius.circular(52),
    clockwise: false,
  )
  // Round the plate, back to the ear.
  ..arcToPoint(const Offset(27.03, 96.34), radius: const Radius.circular(88))
  ..close()
  // Eye.
  ..addOval(Rect.fromCircle(center: const Offset(138, 121), radius: 16));

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color, this.window);

  final Color color;

  /// The part of the grid that fills the canvas.
  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / window.width, size.height / window.height)
      ..translate(-window.left, -window.top)
      ..drawPath(_mark, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.color != color || old.window != window;
}
