import 'package:flutter/widgets.dart';

/// Languages of the MVP.
enum Lang { en, de }

/// Makes the current language available to every widget below it.
class LangScope extends InheritedWidget {
  const LangScope({super.key, required this.lang, required super.child});

  final Lang lang;

  static Lang of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LangScope>()?.lang ?? Lang.en;

  @override
  bool updateShouldNotify(LangScope oldWidget) => lang != oldWidget.lang;
}

extension Translate on BuildContext {
  /// Picks the text for the current language.
  String tr(String en, String de) => LangScope.of(this) == Lang.de ? de : en;
}

/// A text from the catalog in both languages.
class Txt {
  const Txt(this.en, this.de);

  factory Txt.json(Object? json) {
    final map = json as Map<String, dynamic>;
    return Txt(map['en'] as String, map['de'] as String);
  }

  static Txt? maybe(Object? json) => json == null ? null : Txt.json(json);

  final String en;
  final String de;

  String of(BuildContext context) => context.tr(en, de);
}

/// `CHF 24.50`, with an apostrophe for thousands as usual in Switzerland.
String chf(num value) {
  final cents = (value * 100).round();
  final digits = (cents.abs() ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write('’');
    grouped.write(digits[i]);
  }
  final rest = (cents.abs() % 100).toString().padLeft(2, '0');
  return '${cents < 0 ? '-' : ''}CHF $grouped.$rest';
}

/// Whole minutes, never less than one while something is still going on.
int wholeMinutes(Duration d) {
  final minutes = (d.inSeconds / 60).ceil();
  return minutes < 1 ? 1 : minutes;
}

String minutesLabel(BuildContext context, Duration d) =>
    context.tr('${wholeMinutes(d)} min', '${wholeMinutes(d)} Min.');

String metersLabel(double meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

String clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
