import '../../core/format.dart';
import '../theme.dart';
import 'material.dart';

enum GTone { neutral, info, waiting, good, bad, strong }

/// A small flat tag for a state: "New", "Ready", "Sold out".
class StatusTag extends StatelessWidget {
  const StatusTag(
    this.label, {
    super.key,
    this.tone = GTone.neutral,
    this.icon,
  });

  final String label;
  final GTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (fill, text) = switch (tone) {
      GTone.neutral => (p.fill, p.text),
      GTone.info => (p.accentSoft, p.accent),
      GTone.waiting => (GColors.gold, GColors.ink),
      GTone.good => (p.goodSoft, p.good),
      GTone.bad => (p.badSoft, p.bad),
      GTone.strong => (p.text, p.background),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: fill, borderRadius: GRadius.tagAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: text),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GText.label.copyWith(color: text),
            ),
          ),
        ],
      ),
    );
  }
}

/// A gold star and the number, with the count of ratings if given.
class Rating extends StatelessWidget {
  const Rating(this.value, {super.key, this.count, this.color});

  final double value;
  final int? count;

  /// Text colour, for use on a plate colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final number = value.toStringAsFixed(1);
    return Semantics(
      label: context.tr('Rated $number out of 5', 'Bewertung $number von 5'),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 19, color: GColors.gold),
          const SizedBox(width: 3),
          Text(
            number,
            style: GText.smallStrong.copyWith(
              color: color ?? p.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 4),
            Text(
              '($count)',
              style: GText.small.copyWith(color: color ?? p.secondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// An icon and a short fact. Put several into a [Wrap] with spacing 14,
/// instead of joining them with dots.
class InfoBit extends StatelessWidget {
  const InfoBit(this.icon, this.text, {super.key, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.palette.secondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: Icon(icon, size: 17, color: c)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: GText.small.copyWith(
              color: c,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// `CHF 24.50`, with the old price crossed out next to it if there is one.
class Price extends StatelessWidget {
  const Price(this.amount, {super.key, this.was, this.style, this.color});

  /// For the total of an order or the turnover of a day.
  const Price.big(this.amount, {super.key, this.color})
    : was = null,
      style = GText.bigNumber;

  final num amount;
  final num? was;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final now = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        chf(amount),
        maxLines: 1,
        softWrap: false,
        style: (style ?? GText.number).copyWith(color: color ?? p.text),
      ),
    );
    if (was == null) return now;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        now,
        Text(
          chf(was!),
          semanticsLabel: context.tr(
            'before ${chf(was!)}',
            'vorher ${chf(was!)}',
          ),
          style: GText.small.copyWith(
            color: p.secondary,
            decoration: TextDecoration.lineThrough,
            decorationColor: p.secondary,
          ),
        ),
      ],
    );
  }
}

/// The icon for a vehicle name as used in assets/sprites.
IconData vehicleIcon(String vehicle) => switch (vehicle) {
  'bike' => Icons.pedal_bike_rounded,
  'ebike' => Icons.electric_bike_rounded,
  'cargo' => Icons.delivery_dining_rounded,
  'scooter' => Icons.moped_rounded,
  'car' => Icons.directions_car_filled_rounded,
  _ => Icons.directions_walk_rounded,
};

/// Initials on a plate colour, with a small vehicle at the edge.
class PersonBadge extends StatelessWidget {
  const PersonBadge(
    this.name, {
    super.key,
    this.color = GColors.sky,
    this.vehicle,
    this.size = 48,
  });

  final String name;
  final Color color;

  /// `bike`, `ebike`, `cargo`, `scooter` or `car`.
  final String? vehicle;
  final double size;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.first.isEmpty) return '?';
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (parts.first.characters.first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mini = (size * 0.46).clamp(20.0, 34.0);
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: SizedBox(
        width: size + (vehicle == null ? 0 : mini * 0.28),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Text(
                _initials,
                textScaler: TextScaler.noScaling,
                style: GText.subheading.copyWith(
                  color: GColors.ink,
                  fontSize: size * 0.36,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
            if (vehicle != null)
              Positioned(
                right: 0,
                bottom: -2,
                child: Container(
                  width: mini,
                  height: mini,
                  decoration: BoxDecoration(
                    color: p.text,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.surface, width: 2),
                  ),
                  child: Icon(
                    vehicleIcon(vehicle!),
                    size: mini * 0.62,
                    color: p.background,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
