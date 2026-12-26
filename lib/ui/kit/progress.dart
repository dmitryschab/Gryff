import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../theme.dart';
import 'material.dart';

class GStage {
  const GStage(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// The way of an order in three to five stages. The current one is alive:
/// its ring breathes and the line to the next one keeps filling.
///
/// It animates for as long as it is on screen, so in widget tests use `pump`
/// with a time, not `pumpAndSettle`.
class StageTrack extends StatefulWidget {
  const StageTrack({
    super.key,
    required this.stages,
    required this.current,
    this.showLabel = true,
  });

  final List<GStage> stages;

  /// Index of the running stage. `stages.length` means all are done.
  final int current;

  /// Name of the current stage below its circle.
  final bool showLabel;

  @override
  State<StageTrack> createState() => _StageTrackState();
}

class _StageTrackState extends State<StageTrack>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(StageTrack old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    final alive =
        widget.current < widget.stages.length &&
        !MediaQuery.disableAnimationsOf(context);
    if (alive && !_pulse.isAnimating) _pulse.repeat();
    if (!alive && _pulse.isAnimating) _pulse.stop();
    if (!alive) _pulse.value = 0.5;
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = widget.stages.length;
    final current = widget.current.clamp(0, n);
    final shown = widget.stages[math.min(current, n - 1)];
    final step = math.min(current + 1, n);
    return Semantics(
      container: true,
      label: context.tr(
        'Step $step of $n: ${shown.label}',
        'Schritt $step von $n: ${shown.label}',
      ),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final (i, stage) in widget.stages.indexed) ...[
                if (i > 0)
                  Expanded(
                    child: _line(p, done: i <= current, next: i == current + 1),
                  ),
                _circle(p, stage, done: i < current, active: i == current),
              ],
            ],
          ),
          if (widget.showLabel) ...[
            const SizedBox(height: 6),
            _Under(
              share: n == 1 ? 0 : math.min(current, n - 1) / (n - 1),
              child: Text(
                shown.label,
                textAlign: TextAlign.center,
                style: GText.bodyStrong.copyWith(color: p.text),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _circle(
    GPalette p,
    GStage stage, {
    required bool done,
    required bool active,
  }) {
    final fill = done
        ? p.text
        : active
        ? GColors.cobalt
        : p.fill;
    final ink = done
        ? p.background
        : active
        ? GColors.paper
        : p.secondary;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final wave = active ? math.sin(_pulse.value * math.pi) : 0.0;
        return Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? p.accentPale.withValues(alpha: 0.25 + 0.6 * wave)
                : null,
          ),
          child: child,
        );
      },
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
        child: Icon(
          done ? Icons.check_rounded : stage.icon,
          size: 21,
          color: ink,
        ),
      ),
    );
  }

  Widget _line(GPalette p, {required bool done, required bool next}) {
    return SizedBox(
      height: 4,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: done ? p.text : p.fill,
          borderRadius: BorderRadius.circular(2),
        ),
        child: next
            ? AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: Curves.easeInOut.transform(_pulse.value),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: GColors.cobalt.withValues(
                        alpha: 1 - 0.8 * _pulse.value,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

/// Centres its child below a circle of the track, without leaving the sides.
class _Under extends SingleChildRenderObjectWidget {
  const _Under({required this.share, required Widget super.child});

  /// 0 is the first circle, 1 the last.
  final double share;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderUnder(share);

  @override
  void updateRenderObject(BuildContext context, _RenderUnder object) =>
      object.share = share;
}

class _RenderUnder extends RenderShiftedBox {
  _RenderUnder(this._share) : super(null);

  static const _half = 24.0;

  double _share;
  set share(double value) {
    if (value == _share) return;
    _share = value;
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = child!.getDryLayout(constraints.loosen());
    return constraints.constrain(Size(constraints.maxWidth, inner.height));
  }

  @override
  void performLayout() {
    child!.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(
      Size(constraints.maxWidth, child!.size.height),
    );
    final room = math.max(0.0, size.width - child!.size.width);
    final centre = _half + (size.width - 2 * _half) * _share;
    (child!.parentData! as BoxParentData).offset = Offset(
      (centre - child!.size.width / 2).clamp(0.0, room),
      0,
    );
  }
}

/// Time left to answer a courier offer, as a ring that runs empty.
class CountdownRing extends StatefulWidget {
  const CountdownRing({
    super.key,
    required this.deadline,
    required this.total,
    this.size = 96,
    this.onDone,
  });

  final DateTime deadline;

  /// The whole time that was given, for a full ring.
  final Duration total;
  final double size;

  /// Called once when the time is up.
  final VoidCallback? onDone;

  @override
  State<CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<CountdownRing>
    with SingleTickerProviderStateMixin {
  // Its value is the share of time left. The seconds are information, not
  // decoration, so they keep their speed with "reduce motion".
  late final _left = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(CountdownRing old) {
    super.didUpdateWidget(old);
    if (old.deadline != widget.deadline || old.total != widget.total) _start();
  }

  Future<void> _start() async {
    final deadline = widget.deadline;
    final left = deadline.difference(DateTime.now());
    final total = math.max(widget.total.inMilliseconds, 1);
    _left.value = (left.inMilliseconds / total).clamp(0.0, 1.0);
    try {
      if (left > Duration.zero) {
        await _left.animateBack(0, duration: left).orCancel;
      } else {
        // Too late already: report it, but not while building.
        await Future<void>.value();
      }
    } on TickerCanceled {
      return;
    }
    if (mounted && widget.deadline == deadline) widget.onDone?.call();
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnimatedBuilder(
      animation: _left,
      builder: (context, _) {
        final seconds = (_left.value * widget.total.inMilliseconds / 1000)
            .ceil();
        final color = seconds <= 5
            ? GColors.brick
            : seconds <= 10
            ? GColors.gold
            : p.accent;
        return Semantics(
          label: context.tr('Time to answer', 'Zeit zum Antworten'),
          value: '$seconds s',
          excludeSemantics: true,
          child: CustomPaint(
            painter: _RingPainter(_left.value, color, p.fill, widget.size / 12),
            child: SizedBox.square(
              dimension: widget.size,
              child: Center(
                child: Text(
                  '$seconds',
                  textScaler: TextScaler.noScaling,
                  style: GText.bigNumber.copyWith(
                    color: p.text,
                    fontSize: widget.size * 0.36,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.share, this.color, this.track, this.width);

  final double share;
  final Color color;
  final Color track;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, paint..color = track);
    if (share <= 0) return;
    // Runs empty clockwise: the end stays at twelve o'clock.
    final sweep = 2 * math.pi * share;
    canvas.drawArc(
      rect,
      -math.pi / 2 - sweep,
      sweep,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.share != share || old.color != color || old.track != track;
}

/// Swipe to confirm, for things that cannot be undone while riding.
/// A screen reader confirms it with a double tap.
class SwipeAction extends StatefulWidget {
  const SwipeAction({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.icon = Icons.keyboard_double_arrow_right_rounded,
    this.color = GColors.cobalt,
  });

  final String label;
  final VoidCallback onConfirmed;
  final IconData icon;
  final Color color;

  @override
  State<SwipeAction> createState() => _SwipeActionState();
}

class _SwipeActionState extends State<SwipeAction>
    with SingleTickerProviderStateMixin {
  static const _height = 64.0;
  static const _inset = 6.0;
  static const _thumb = _height - 2 * _inset;

  late final _pos = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  bool _done = false;

  @override
  void didUpdateWidget(SwipeAction old) {
    super.didUpdateWidget(old);
    // The next step got the same place: start again.
    if (old.label != widget.label) {
      _done = false;
      _pos.value = 0;
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_done) return;
    setState(() => _done = true);
    HapticFeedback.mediumImpact();
    _pos.animateTo(1, curve: Curves.easeOut);
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.color.computeLuminance() < 0.3
        ? GColors.paper
        : GColors.ink;
    return Semantics(
      container: true,
      button: true,
      enabled: !_done,
      label: widget.label,
      hint: context.tr('Swipe right to confirm', 'Zum Bestätigen wischen'),
      onTap: _done ? null : _confirm,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final way = box.maxWidth - _thumb - 2 * _inset;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: _done
                ? null
                : (d) => _pos.value += d.delta.dx / way,
            onHorizontalDragEnd: _done
                ? null
                : (d) {
                    final flung = (d.primaryVelocity ?? 0) > 900;
                    if (_pos.value > 0.7 || (flung && _pos.value > 0.3)) {
                      _confirm();
                    } else {
                      _pos.animateBack(0, curve: Curves.easeOut);
                    }
                  },
            child: AnimatedBuilder(
              animation: _pos,
              builder: (context, _) => Container(
                height: _height,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: GRadius.controlAll,
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      left: _height + 4,
                      right: 16,
                      child: Center(
                        child: Opacity(
                          opacity: (1 - _pos.value * 1.6).clamp(0.0, 1.0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              style: GText.subheading.copyWith(color: ink),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: _inset + way * _pos.value,
                      top: _inset,
                      child: Container(
                        width: _thumb,
                        height: _thumb,
                        decoration: const BoxDecoration(
                          color: GColors.paper,
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                        ),
                        child: Icon(
                          _done ? Icons.check_rounded : widget.icon,
                          size: 28,
                          color: GColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
