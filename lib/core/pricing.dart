import 'models.dart';

/// Every business number of the mock in one place.
/// All of them are PLACEHOLDERS until the founders decide.
abstract final class Pricing {
  /// What the customer pays for delivery: grows with the street distance.
  static double deliveryFee(double meters) {
    const included = 1500.0;
    if (meters <= included) return 3.90;
    final steps = ((meters - included) / 500).ceil();
    final fee = 3.90 + steps * 0.50;
    return fee > 8.90 ? 8.90 : fee;
  }

  /// Fills a small basket up to the restaurant's minimum.
  static double smallOrderFee(double subtotal, double minOrder) {
    if (subtotal <= 0 || subtotal >= minOrder) return 0;
    final gap = minOrder - subtotal;
    return gap > 5 ? 5 : gap;
  }

  /// Price list of the delivery companies: fixed per zone and agreed in advance.
  static const partnerZones = [(km: 2, price: 9.90), (km: 4, price: 12.90), (km: 99, price: 16.90)];

  /// What the restaurant pays when a partner company delivers.
  static double partnerPrice(double meters) =>
      partnerZones.firstWhere((zone) => meters <= zone.km * 1000).price;

  /// Hourly wage of couriers. The cantonal minimum with holiday pay is just below it.
  static const wagePerHour = 24.50;

  static const tips = [0.0, 1.0, 2.0, 4.0];

  /// Swiss VAT rates in force in 2026.
  static const vatFood = 0.026;
  static const vatStandard = 0.081;

  /// VAT contained in an order, keyed by rate. Delivery and small order fee
  /// follow the dishes, split by value. The tip carries none, and neither does
  /// alcohol that went back.
  static Map<double, double> vatIncluded(Order order) {
    if (order.subtotal <= 0) return const {};
    final share = 1 + (order.deliveryFee + order.smallOrderFee) / order.subtotal;
    final drinks = order.lines.where((l) => l.dish.alcohol > 0).fold<double>(0, (sum, l) => sum + l.total);
    final alcohol = drinks * share - order.refund;
    final food = (order.subtotal - drinks) * share;
    return {
      if (food > 0) vatFood: food * vatFood / (1 + vatFood),
      if (alcohol > 0) vatStandard: alcohol * vatStandard / (1 + vatStandard),
    };
  }
}
