import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../core/format.dart';
import '../../../ui/kit.dart';
import 'shell_role.dart';

/// The first screen: pick a side. Three bands of colour fill the page, each
/// with something round seen from above.
class RolePicker extends StatelessWidget {
  const RolePicker({
    super.key,
    required this.lang,
    required this.onLang,
    required this.onPick,
  });

  final Lang lang;
  final ValueChanged<Lang> onLang;
  final ValueChanged<ShellRole> onPick;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Material(
        color: GColors.paper,
        child: LayoutBuilder(
          builder: (context, box) {
            final safe = MediaQuery.paddingOf(context);
            // On a low screen the page scrolls instead of squeezing.
            final band = math.max(
              148.0,
              (box.maxHeight - safe.top - safe.bottom - 208) / 3,
            );
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Top(lang: lang, onLang: onLang, safeTop: safe.top),
                    Column(
                      children: [
                        _Band(
                          role: ShellRole.customer,
                          color: GColors.salmon,
                          height: band,
                          onPick: onPick,
                        ),
                        _Band(
                          role: ShellRole.restaurant,
                          color: GColors.butter,
                          height: band,
                          onPick: onPick,
                        ),
                        _Band(
                          role: ShellRole.courier,
                          color: GColors.night,
                          height: band + safe.bottom,
                          bottom: safe.bottom,
                          onPick: onPick,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Top extends StatelessWidget {
  const _Top({required this.lang, required this.onLang, required this.safeTop});

  final Lang lang;
  final ValueChanged<Lang> onLang;
  final double safeTop;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, safeTop + 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: GryffMark(size: 76, color: GColors.ink),
                ),
              ),
              SizedBox(
                width: 116,
                child: GSegmented<Lang>(
                  value: lang,
                  onChanged: onLang,
                  segments: const [
                    GSegment(Lang.en, 'EN'),
                    GSegment(Lang.de, 'DE'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(
              'Good food from your quarter, brought to your door.',
              'Gutes Essen aus deinem Quartier, bis an deine Tür.',
            ),
            style: GText.heading.copyWith(color: GColors.ink),
          ),
        ],
      ),
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({
    required this.role,
    required this.color,
    required this.height,
    required this.onPick,
    this.bottom = 0,
  });

  final ShellRole role;
  final Color color;
  final double height;
  final double bottom;
  final ValueChanged<ShellRole> onPick;

  @override
  Widget build(BuildContext context) {
    final dark = color == GColors.night;
    final ink = dark ? GColors.paper : GColors.ink;
    final label = role.action(context);
    final picture = (height - bottom) * 0.92;
    return GTap(
      onTap: () => onPick(role),
      label: label,
      focusRadius: BorderRadius.zero,
      builder: (context, pressed) => Container(
        height: height,
        width: double.infinity,
        color: pressedShade(color, pressed),
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                right: -picture * 0.12,
                top: (height - bottom - picture) / 2,
                child: AnimatedRotation(
                  turns: pressed ? 0.02 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: _RolePicture(role: role, size: picture),
                ),
              ),
              Positioned(
                left: 20,
                top: 0,
                bottom: bottom,
                right: picture * 0.88 + 12,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FitWords(
                    child: Text(
                      label,
                      style: GText.display.copyWith(color: ink),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RolePicture extends StatelessWidget {
  const _RolePicture({required this.role, required this.size});

  final ShellRole role;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = switch (role) {
      ShellRole.customer => Icons.restaurant_rounded,
      ShellRole.restaurant => Icons.soup_kitchen_rounded,
      ShellRole.courier => Icons.pedal_bike_rounded,
    };
    return Image.asset(
      role.asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stack) => EmptyPlate(
        size: size,
        child: Icon(icon, size: size * 0.34, color: GColors.ink),
      ),
    );
  }
}
