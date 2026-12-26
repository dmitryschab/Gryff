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

  /// What the restaurant pays Gryff when a partner courier delivers.
  static double partnerPrice(double meters) => _toFiveCents(6.50 + meters / 1000 * 1.20);

  /// What a partner courier earns for the job, tip not included.
  static double partnerPay(double meters) => _toFiveCents(6.00 + meters / 1000 * 1.10);

  static const tips = [0.0, 1.0, 2.0, 4.0];

  /// Swiss VAT rates in force in 2026.
  static const vatFood = 0.026;
  static const vatStandard = 0.081;

  /// VAT contained in an order, keyed by rate. The tip carries none.
  static Map<double, double> vatIncluded(Order order) {
    var alcohol = 0.0;
    for (final line in order.lines) {
      if (line.dish.alcohol > 0) alcohol += line.total;
    }
    final food = order.subtotal - alcohol + order.deliveryFee + order.smallOrderFee;
    return {
      if (food > 0) vatFood: food * vatFood / (1 + vatFood),
      if (alcohol > 0) vatStandard: alcohol * vatStandard / (1 + vatStandard),
    };
  }

  /// The smallest Swiss coin is five Rappen.
  static double _toFiveCents(double value) => (value * 20).round() / 20;
}
