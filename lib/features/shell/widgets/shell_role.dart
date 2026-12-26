import '../../../core/format.dart';
import '../../../ui/kit.dart';

/// The three sides of the demo, in the order of the strip.
enum ShellRole {
  customer('customer'),
  restaurant('restaurant'),
  courier('courier');

  const ShellRole(this.id);

  final String id;

  /// `assets/sprites/role_customer.webp` and so on.
  String get asset => 'assets/sprites/role_$id.webp';

  /// Short name for the strip.
  String name(BuildContext context) => switch (this) {
    customer => context.tr('Customer', 'Kundschaft'),
    restaurant => context.tr('Restaurant', 'Restaurant'),
    courier => context.tr('Courier', 'Kurier'),
  };

  /// What you do in this role, for the first screen.
  String action(BuildContext context) => switch (this) {
    customer => context.tr('Order food', 'Essen bestellen'),
    restaurant => context.tr('Run a restaurant', 'Restaurant führen'),
    courier => context.tr('Deliver', 'Ausliefern'),
  };
}
