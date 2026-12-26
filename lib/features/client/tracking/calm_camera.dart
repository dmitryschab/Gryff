import 'dart:async';

import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';

/// Keeps what matters in the picture without nervous jumps: it looks every
/// few seconds and then glides. A finger on the map switches it off.
class CalmCamera {
  CalmCamera({
    required TickerProvider vsync,
    required this.points,
    required this.padding,
    required this.still,
  }) : _move = AnimationController(vsync: vsync, duration: _glide) {
    _move.addListener(_step);
  }

  static const _glide = Duration(milliseconds: 1600);
  static const _every = Duration(seconds: 3);

  final MapController map = MapController();

  /// What has to be visible right now.
  final List<LatLng> Function() points;
  final EdgeInsets Function() padding;

  /// "Reduce motion" is on.
  final bool Function() still;

  final ValueNotifier<bool> following = ValueNotifier(true);
  final AnimationController _move;
  Timer? _timer;
  late LatLng _fromCenter, _toCenter;
  late double _fromZoom, _toZoom;

  void start() {
    frame(glide: false);
    _timer ??= Timer.periodic(_every, (_) => frame());
  }

  /// The customer moved the map.
  void release() {
    _move.stop();
    following.value = false;
  }

  void follow() {
    following.value = true;
    frame();
  }

  void frame({bool glide = true}) {
    if (!following.value) return;
    final target = CameraFit.coordinates(
      coordinates: points(),
      padding: padding(),
      maxZoom: 16.4,
    ).fit(map.camera);
    _fromCenter = map.camera.center;
    _fromZoom = map.camera.zoom;
    _toCenter = target.center;
    _toZoom = target.zoom;
    if (!glide || still()) {
      map.move(_toCenter, _toZoom);
      return;
    }
    _move.forward(from: 0);
  }

  void _step() {
    if (!following.value) return;
    final t = Curves.easeInOut.transform(_move.value);
    map.move(
      LatLng(
        _fromCenter.latitude + (_toCenter.latitude - _fromCenter.latitude) * t,
        _fromCenter.longitude +
            (_toCenter.longitude - _fromCenter.longitude) * t,
      ),
      _fromZoom + (_toZoom - _fromZoom) * t,
    );
  }

  void dispose() {
    _timer?.cancel();
    _move.dispose();
    following.dispose();
    map.dispose();
  }
}
