import 'material.dart';

/// Draws [child] at [zoom] times its size: text, icons, plates and gaps alike.
/// The child gets a screen that is larger by the same amount, so it fills up.
class Zoomed extends StatelessWidget {
  const Zoomed({super.key, required this.zoom, required this.child});

  final double zoom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size / zoom;
    return FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: MediaQuery(
          data: media.copyWith(
            size: size,
            devicePixelRatio: media.devicePixelRatio * zoom,
            padding: media.padding / zoom,
            viewPadding: media.viewPadding / zoom,
            viewInsets: media.viewInsets / zoom,
            systemGestureInsets: media.systemGestureInsets / zoom,
          ),
          child: child,
        ),
      ),
    );
  }
}
