import 'package:flutter/widgets.dart';

import '../../../core/format.dart';
import '../../../core/models.dart';

/// "Clarastrasse 12" of "Clarastrasse 12, 4058 Basel".
String doorOf(Place place) => place.line.split(',').first.trim();

/// The street without its number. All a courier learns before accepting.
String streetOf(Place place) => doorOf(place).replaceFirst(RegExp(r'\s+\d+\s*[a-zA-Z]?$'), '');

/// "zur Clarastrasse", "zum Burgweg", "zur Mittleren Strasse". Only German needs it.
String zurStrasse(String street) {
  // "Am Krayenrain" brings its own preposition.
  if (RegExp(r'^(Am|An|Auf|Im|In|Hinter|Ob) ').hasMatch(street)) return 'Richtung $street';
  final name = street.toLowerCase();
  final bent = street.replaceFirstMapped(
    RegExp(r'^(Alte|Neue|Freie|Lange|Grosse|Kleine|Weisse|Mittlere|Obere|Untere|Innere|Aeussere|Äussere|Vordere|Hintere)r? '),
    (m) => '${m[1]}n ',
  );
  if (RegExp(r'(strasse|gasse|allee|anlage|passage|promenade|vorstadt|brücke)$').hasMatch(name)) {
    return 'zur $bent';
  }
  if (RegExp(r'(weg|platz|graben|ring|rain|quai|berg|steg)$').hasMatch(name)) return 'zum $bent';
  return 'Richtung $street';
}

String townOf(Place place) => '${place.postcode} Basel';

/// The quarter an address lies in, by its postcode.
String districtOf(Place place) => switch (place.postcode) {
  '4051' => 'Altstadt',
  '4052' => 'St. Alban',
  '4053' => 'Gundeldingen',
  '4054' => 'Bachletten',
  '4055' => 'Gotthelf',
  '4056' => 'St. Johann',
  '4057' => 'Matthäus',
  '4058' => 'Clara',
  _ => 'Basel',
};

/// "2 h 14 min"
String hoursLabel(BuildContext context, Duration d) {
  final hours = d.inHours, minutes = d.inMinutes % 60;
  if (hours == 0) return context.tr('$minutes min', '$minutes Min.');
  if (minutes == 0) return context.tr('$hours h', '$hours Std.');
  return context.tr('$hours h $minutes min', '$hours Std. $minutes Min.');
}

/// "3 items"
String itemsLabel(BuildContext context, int count) =>
    count == 1 ? context.tr('1 item', '1 Artikel') : context.tr('$count items', '$count Artikel');

/// "1 delivery", "7 deliveries"
String deliveriesLabel(BuildContext context, int count) => count == 1
    ? context.tr('1 delivery', '1 Lieferung')
    : context.tr('$count deliveries', '$count Lieferungen');

String dayName(BuildContext context, DateTime day) => (LangScope.of(context) == Lang.de
    ? const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So']
    : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])[day.weekday - 1];

String dateLabel(DateTime day) =>
    '${day.day.toString().padLeft(2, '0')}.${day.month.toString().padLeft(2, '0')}.${day.year}';
