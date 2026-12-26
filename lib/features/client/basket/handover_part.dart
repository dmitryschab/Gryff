import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';

/// Alcohol needs a look at an ID and cash needs a hand, so both have to be
/// handed over in person.
bool canLeaveAtDoor(GryffStore store) =>
    store.payWith != PayWith.cash &&
    !store.basket.any((l) => l.dish.alcohol > 0);

/// Hand over or leave at the door, and the notes.
class HandoverPart extends StatelessWidget {
  const HandoverPart({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final draft = store.draft;
    final free = canLeaveAtDoor(store);
    final atDoor = free && draft.leaveAtDoor;
    void leave(bool value) => store.update(() => draft.leaveAtDoor = value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!order.pickup) ...[
          SectionHeader(context.tr('At the door', 'An der Tür')),
          GRadioRow(
            title: context.tr('Hand it to me', 'Mir übergeben'),
            selected: !atDoor,
            onTap: () => leave(false),
          ),
          GRadioRow(
            title: context.tr('Leave it at the door', 'Vor die Tür stellen'),
            subtitle: free
                ? null
                : order.minAge > 0
                ? context.tr(
                    'Not possible with alcohol, your ID has to be checked.',
                    'Geht nicht mit Alkohol, dein Ausweis wird geprüft.',
                  )
                : context.tr(
                    'Not possible when you pay cash.',
                    'Geht nicht, wenn du bar zahlst.',
                  ),
            selected: atDoor,
            onTap: free ? () => leave(true) : null,
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              if (!order.pickup) ...[
                GField(
                  label: context.tr(
                    'Note to the courier',
                    'Bemerkung an den Kurier',
                  ),
                  hint: context.tr(
                    'For example second courtyard',
                    'Zum Beispiel zweiter Hinterhof',
                  ),
                  initialValue: draft.courierNote,
                  onChanged: (value) => draft.courierNote = value,
                  maxLines: 3,
                  maxLength: 140,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: GSpace.l),
              ],
              GField(
                label: context.tr(
                  'Note to the restaurant',
                  'Bemerkung ans Restaurant',
                ),
                hint: context.tr(
                  'For example chopsticks for two',
                  'Zum Beispiel Stäbchen für zwei',
                ),
                initialValue: draft.kitchenNote,
                onChanged: (value) => draft.kitchenNote = value,
                maxLines: 3,
                maxLength: 140,
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
