import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';

/// What happens to an order right now, in words.
class OrderStory {
  const OrderStory(this.title, this.detail);

  factory OrderStory.of(BuildContext context, GryffStore store, Order o) {
    String tr(String en, String de) => context.tr(en, de);
    final shop = store.restaurant(o.restaurantId).name;
    final name = store.courierOf(o)?.name ?? '';
    final from = store.partnerOf(o)?.name ?? shop;
    // Only once somebody has agreed to do it.
    final coming =
        o.courierState.index >= CourierState.toRestaurant.index && name != '';

    switch (o.phase) {
      case OrderPhase.placed:
        return OrderStory(
          tr('Sent to $shop', 'An $shop gesendet'),
          tr(
            'Until the restaurant accepts, you can cancel for free.',
            'Bis das Restaurant annimmt, kannst du gratis stornieren.',
          ),
        );
      case OrderPhase.preparing:
        final ready = o.kitchen == KitchenState.ready;
        final title = ready
            ? tr('Your food is ready', 'Dein Essen ist bereit')
            : tr('$shop is cooking', '$shop kocht');
        if (o.pickup) {
          return OrderStory(
            title,
            tr(
              'We will tell you when it is ready.',
              'Wir melden uns, sobald du es holen kannst.',
            ),
          );
        }
        if (!coming) {
          return OrderStory(
            title,
            ready
                ? tr(
                    '$shop is arranging the delivery.',
                    '$shop organisiert gerade die Lieferung.',
                  )
                : tr(
                    'The delivery is arranged in the meantime.',
                    'Inzwischen wird die Lieferung organisiert.',
                  ),
          );
        }
        final own = o.partnerId == null;
        if (o.courierState == CourierState.atRestaurant) {
          return OrderStory(
            title,
            own
                ? tr(
                    '$name is waiting for it at the counter',
                    '$name wartet an der Theke darauf',
                  )
                : tr(
                    '$name from $from is at the restaurant',
                    '$name von $from ist im Restaurant',
                  ),
          );
        }
        return OrderStory(
          title,
          tr('$name from $from picks it up', '$name von $from holt es ab'),
        );
      case OrderPhase.onTheWay:
        return OrderStory(
          tr('$name is on the way to you', '$name ist auf dem Weg zu dir'),
          o.minAge > 0
              ? tr(
                  'Have your ID ready, your order has alcohol.',
                  'Halte deinen Ausweis bereit, es ist Alkohol dabei.',
                )
              : tr(
                  'Follow the ride on the map until your food is there.',
                  'Bis dein Essen da ist, siehst du den Weg auf der Karte.',
                ),
        );
      case OrderPhase.arrived:
        return OrderStory(
          tr('$name is at your door', '$name steht vor deiner Tür'),
          o.alcoholKept
              ? tr(
                  'The alcohol goes back. You get ${amount(o.refund)} back.',
                  'Der Alkohol geht zurück. Du bekommst ${amount(o.refund)} zurück.',
                )
              : o.minAge > 0
              ? tr(
                  'Please show your ID for the alcohol.',
                  'Zeig bitte deinen Ausweis für den Alkohol.',
                )
              : o.leaveAtDoor
              ? tr(
                  'Your food is put down in front of the door.',
                  'Dein Essen wird vor die Tür gestellt.',
                )
              : tr('Enjoy your meal!', 'E Guete!'),
        );
      case OrderPhase.readyForPickup:
        return OrderStory(
          tr('Ready to collect', 'Bereit zum Abholen'),
          o.minAge > 0
              ? tr(
                  'Say number ${o.number} at the counter and show your ID.',
                  'Nenn an der Theke die Nummer ${o.number} und zeig deinen Ausweis.',
                )
              : tr(
                  'Say number ${o.number} at the counter.',
                  'Nenn an der Theke die Nummer ${o.number}.',
                ),
        );
      case OrderPhase.delivered:
        return OrderStory(tr('Delivered', 'Geliefert'), '');
      case OrderPhase.pickedUp:
        return OrderStory(tr('Collected', 'Abgeholt'), '');
      case OrderPhase.declined:
        return OrderStory(
          tr('$shop had to decline', '$shop musste ablehnen'),
          o.endReason?.of(context) ?? '',
        );
      case OrderPhase.cancelled:
        return OrderStory(tr('Cancelled', 'Storniert'), '');
    }
  }

  final String title;
  final String detail;
}

/// Phases in which "min left" makes sense.
bool hasMinutes(Order o) => switch (o.phase) {
  OrderPhase.placed || OrderPhase.preparing || OrderPhase.onTheWay => true,
  _ => false,
};

List<GStage> stagesOf(BuildContext context, Order o) => o.pickup
    ? [
        GStage(context.tr('Sent', 'Gesendet'), Icons.receipt_long_rounded),
        GStage(
          context.tr('In the kitchen', 'In der Küche'),
          Icons.soup_kitchen_rounded,
        ),
        GStage(context.tr('Ready', 'Bereit'), Icons.storefront_rounded),
      ]
    : [
        GStage(context.tr('Sent', 'Gesendet'), Icons.receipt_long_rounded),
        GStage(
          context.tr('In the kitchen', 'In der Küche'),
          Icons.soup_kitchen_rounded,
        ),
        GStage(
          context.tr('On the way', 'Unterwegs'),
          vehicleIcon(
            GryffScope.of(context).courierOf(o)?.vehicle.name ?? 'bike',
          ),
        ),
        GStage(context.tr('With you', 'Bei dir'), Icons.home_rounded),
      ];

int stageIndex(Order o) => switch (o.phase) {
  OrderPhase.placed => 0,
  OrderPhase.preparing => 1,
  OrderPhase.onTheWay || OrderPhase.readyForPickup => 2,
  OrderPhase.arrived => 3,
  _ => 4,
};
