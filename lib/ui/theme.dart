import 'package:flutter/services.dart';

import 'kit/material.dart';

/// Every colour of the app. See docs/DESIGN.md.
abstract final class GColors {
  static const ink = Color(0xFF000000);
  static const paper = Color(0xFFFFFFFF);
  static const cobalt = Color(0xFF1B3CFF);
  static const cobaltSoft = Color(0xFFE8ECFF);
  static const mist = Color(0xFFF2F4F8);
  static const line = Color(0xFFE3E6ED);
  static const slate = Color(0xFF596072);
  static const gold = Color(0xFFFFC21A);
  static const leaf = Color(0xFF0E9F5B);
  static const leafDeep = Color(0xFF087443);
  static const brick = Color(0xFFD93A1E);

  // Tints of the tokens above, only used as a fill behind small text.
  static const goldSoft = Color(0xFFFFEFC2);
  static const leafSoft = Color(0xFFDDF4E8);
  static const brickSoft = Color(0xFFFCE7E2);
  static const brickDeep = Color(0xFFAE2A12);
  static const cobaltPale = Color(0xFFBAC5FF);

  // Courier role.
  static const night = Color(0xFF0A0D14);
  static const nightCard = Color(0xFF151A26);
  static const nightLine = Color(0xFF262D3D);
  static const nightText = Color(0xFFA3ACC0);
  static const cobaltBright = Color(0xFF6C86FF);

  // Plate colours. Text on them is always ink.
  static const salmon = Color(0xFFFF9C8A);
  static const mustard = Color(0xFFF7C548);
  static const mint = Color(0xFFA8E6CF);
  static const sky = Color(0xFFA9CCFF);
  static const tomato = Color(0xFFFF7A5C);
  static const lilac = Color(0xFFCDB7FF);
  static const matcha = Color(0xFFC5DB7A);
  static const butter = Color(0xFFFFE08A);
  static const rose = Color(0xFFFFB3CC);
  static const aqua = Color(0xFF9BE3E6);
  static const peach = Color(0xFFFFC49B);
  static const clay = Color(0xFFE8B79A);

  static const plates = [
    salmon, mustard, mint, sky, tomato, lilac, //
    matcha, butter, rose, aqua, peach, clay,
  ];
}

/// The colours that change between the light roles and the dark courier role.
/// Read it with `context.palette`.
@immutable
class GPalette {
  const GPalette._({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.fill,
    required this.line,
    required this.text,
    required this.secondary,
    required this.accent,
    required this.accentSoft,
    required this.accentPale,
    required this.good,
    required this.goodSoft,
    required this.bad,
    required this.badSoft,
    required this.waitSoft,
  });

  static const light = GPalette._(
    isDark: false,
    background: GColors.paper,
    surface: GColors.paper,
    fill: GColors.mist,
    line: GColors.line,
    text: GColors.ink,
    secondary: GColors.slate,
    accent: GColors.cobalt,
    accentSoft: GColors.cobaltSoft,
    accentPale: GColors.cobaltPale,
    good: GColors.leafDeep,
    goodSoft: GColors.leafSoft,
    bad: GColors.brickDeep,
    badSoft: GColors.brickSoft,
    waitSoft: GColors.goldSoft,
  );

  static const dark = GPalette._(
    isDark: true,
    background: GColors.night,
    surface: GColors.nightCard,
    fill: GColors.nightLine,
    line: GColors.nightLine,
    text: GColors.paper,
    secondary: GColors.nightText,
    accent: GColors.cobaltBright,
    accentSoft: Color(0xFF1D2650),
    accentPale: Color(0xFF3B4A8F),
    good: Color(0xFF5FD79D),
    goodSoft: Color(0xFF10352A),
    bad: Color(0xFFFF8E78),
    badSoft: Color(0xFF43201B),
    waitSoft: Color(0xFF43360F),
  );

  static GPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final bool isDark;

  /// Page background.
  final Color background;

  /// Cards, sheets and bars.
  final Color surface;

  /// Inputs and quiet buttons.
  final Color fill;
  final Color line;
  final Color text;
  final Color secondary;

  /// Links, active icons and lines. For a filled button use [GColors.cobalt].
  final Color accent;
  final Color accentSoft;
  final Color accentPale;
  final Color good;
  final Color goodSoft;
  final Color bad;
  final Color badSoft;
  final Color waitSoft;
}

extension GPaletteOfContext on BuildContext {
  GPalette get palette => GPalette.of(this);
}

/// Every text style of the app. They carry no colour, so they take the colour
/// of the theme. Change it with the helpers in [GTextColor].
abstract final class GText {
  static const _body = 'Archivo';
  static const _wide = 'ArchivoWide';
  static const _even = TextLeadingDistribution.even;
  static const _tabular = [FontFeature.tabularFigures()];

  /// One per screen at most: the big greeting or the time to arrival.
  static const display = TextStyle(
    fontFamily: _wide,
    fontWeight: FontWeight.w900,
    fontSize: 34,
    height: 1.04,
    letterSpacing: -1,
    leadingDistribution: _even,
  );

  /// Screen titles and restaurant names.
  static const title = TextStyle(
    fontFamily: _wide,
    fontWeight: FontWeight.w800,
    fontSize: 25,
    height: 1.12,
    letterSpacing: -0.6,
    leadingDistribution: _even,
  );

  /// Sections inside a screen.
  static const heading = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w800,
    fontSize: 20,
    height: 1.2,
    letterSpacing: -0.3,
    leadingDistribution: _even,
  );

  /// Names of dishes, orders and rows that lead a group.
  static const subheading = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w700,
    fontSize: 17,
    height: 1.25,
    letterSpacing: -0.1,
    leadingDistribution: _even,
  );

  static const body = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w400,
    fontSize: 16,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: _even,
  );

  static const bodyStrong = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w600,
    fontSize: 16,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: _even,
  );

  static const small = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w400,
    fontSize: 14,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: _even,
  );

  static const smallStrong = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w600,
    fontSize: 14,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: _even,
  );

  /// Field labels, tags and the bottom bar.
  static const label = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w600,
    fontSize: 13,
    height: 1.25,
    letterSpacing: 0,
    leadingDistribution: _even,
  );

  /// Prices and times: every digit has the same width.
  static const number = TextStyle(
    fontFamily: _body,
    fontWeight: FontWeight.w600,
    fontSize: 16,
    height: 1.25,
    letterSpacing: 0,
    leadingDistribution: _even,
    fontFeatures: _tabular,
  );

  /// Turnover of the day, minutes to arrival.
  static const bigNumber = TextStyle(
    fontFamily: _wide,
    fontWeight: FontWeight.w800,
    fontSize: 40,
    height: 1.05,
    letterSpacing: -1.2,
    leadingDistribution: _even,
    fontFeatures: _tabular,
  );
}

/// `GText.small.secondary(context)`, `GText.body.tint(GColors.brick)`.
extension GTextColor on TextStyle {
  TextStyle tint(Color color) => copyWith(color: color);
  TextStyle secondary(BuildContext context) =>
      copyWith(color: context.palette.secondary);
  TextStyle accent(BuildContext context) =>
      copyWith(color: context.palette.accent);
  TextStyle get onInk => copyWith(color: GColors.paper);
  TextStyle get onPlate => copyWith(color: GColors.ink);
}

/// The 4 px grid.
abstract final class GSpace {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;

  /// Side margin of every screen.
  static const double side = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 48;

  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: side);
}

abstract final class GRadius {
  static const double sheet = 28;
  static const double card = 20;
  static const double control = 16;
  static const double tag = 8;
  static const double round = 999;

  static const BorderRadius sheetTop = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius controlAll = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius tagAll = BorderRadius.all(Radius.circular(tag));
}

/// The one shadow. Only for things that float over other content.
abstract final class GShadow {
  static const float = [
    BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3)),
  ];
}

/// Black on white for customer and restaurant, [dark] for the courier.
ThemeData gryffTheme({bool dark = false}) {
  final p = dark ? GPalette.dark : GPalette.light;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: GColors.cobalt,
    onPrimary: GColors.paper,
    primaryContainer: p.accentSoft,
    onPrimaryContainer: p.accent,
    secondary: p.text,
    onSecondary: p.background,
    error: p.bad,
    onError: dark ? GColors.ink : GColors.paper,
    surface: p.background,
    onSurface: p.text,
    onSurfaceVariant: p.secondary,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
    surfaceContainerHighest: p.fill,
    outline: p.secondary,
    outlineVariant: p.line,
    shadow: GColors.ink,
    surfaceTint: Colors.transparent,
  );
  TextStyle ink(TextStyle s) => s.copyWith(color: p.text);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Archivo',
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: p.text.withValues(alpha: 0.05),
    hoverColor: p.text.withValues(alpha: 0.03),
    textTheme: TextTheme(
      displayLarge: ink(GText.display),
      displayMedium: ink(GText.display),
      displaySmall: ink(GText.display),
      headlineLarge: ink(GText.title),
      headlineMedium: ink(GText.title),
      headlineSmall: ink(GText.title),
      titleLarge: ink(GText.heading),
      titleMedium: ink(GText.subheading),
      titleSmall: ink(GText.bodyStrong),
      bodyLarge: ink(GText.body),
      bodyMedium: ink(GText.body),
      bodySmall: ink(GText.small),
      labelLarge: ink(GText.bodyStrong),
      labelMedium: ink(GText.label),
      labelSmall: ink(GText.label),
    ),
    iconTheme: IconThemeData(color: p.text, size: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: GSpace.side,
      titleTextStyle: ink(GText.heading),
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: GRadius.sheetTop),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(GRadius.sheet)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accentPale,
      selectionHandleColor: p.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
  );
}
