import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import 'format.dart';
import 'models.dart';

/// Reads assets/data/catalog.json. The format is described in docs/ARCHITECTURE.md.
Future<List<Restaurant>> loadCatalog(AssetBundle bundle) async =>
    parseCatalog(await bundle.loadString('assets/data/catalog.json'));

List<Restaurant> parseCatalog(String source) {
  final root = jsonDecode(source) as Map<String, dynamic>;
  return [for (final r in root['restaurants'] as List) _restaurant(r as Map<String, dynamic>)];
}

Restaurant _restaurant(Map<String, dynamic> j) {
  final id = j['id'] as String;
  return Restaurant(
    id: id,
    name: j['name'] as String,
    real: j['real'] as bool? ?? false,
    cuisine: Txt.json(j['cuisine']),
    categories: _strings(j['categories']),
    blurb: Txt.json(j['blurb']),
    address: j['address'] as String,
    district: j['district'] as String,
    position: LatLng(_num(j['lat']), _num(j['lng'])),
    carFreeZone: j['carFreeZone'] as bool? ?? false,
    color: _color(j['color'] as String),
    rating: _num(j['rating']),
    ratingCount: (j['ratingCount'] as num).toInt(),
    priceLevel: (j['priceLevel'] as num).toInt(),
    prepMinutes: (j['prepMinutes'] as num).toInt(),
    minOrder: _num(j['minOrder'] ?? 0),
    hours: j['hours'] as String?,
    heroPlates: _strings(j['heroPlates']),
    menu: [
      for (final s in j['menu'] as List)
        MenuSection(
          id: s['id'] as String,
          name: Txt.json(s['name']),
          dishes: [for (final d in s['items'] as List) _dish(d as Map<String, dynamic>, id)],
        ),
    ],
  );
}

Dish _dish(Map<String, dynamic> j, String restaurantId) => Dish(
  id: j['id'] as String,
  restaurantId: restaurantId,
  name: Txt.json(j['name']),
  desc: Txt.json(j['desc']),
  price: _num(j['price']),
  image: j['image'] as String?,
  popular: j['popular'] as bool? ?? false,
  tags: _strings(j['tags']),
  allergens: j['allergens'] == null ? null : _strings(j['allergens']),
  origin: Txt.maybe(j['origin']),
  alcohol: (j['alcohol'] as num? ?? 0).toInt(),
  options: [
    for (final o in j['options'] as List? ?? const [])
      OptionGroup(
        id: o['id'] as String,
        name: Txt.json(o['name']),
        min: (o['min'] as num).toInt(),
        max: (o['max'] as num).toInt(),
        choices: [
          for (final c in o['choices'] as List)
            Choice(id: c['id'] as String, name: Txt.json(c['name']), price: _num(c['price'])),
        ],
      ),
  ],
);

double _num(Object? value) => (value as num).toDouble();

List<String> _strings(Object? value) => [for (final v in value as List? ?? const []) v as String];

Color _color(String hex) => Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);
