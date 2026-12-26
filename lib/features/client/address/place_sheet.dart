import '../../../core/format.dart';
import '../../../core/geo/basel_geo.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import '../common/labels.dart';
import 'pins.dart';

/// Floor and door code for an address that was just found. Saving also makes
/// it the delivery address.
Future<void> newPlace(BuildContext context, AddressHit hit) => _open(
  context,
  Place(line: hit.line, postcode: hit.postcode, position: hit.position),
);

/// Changes a saved place, or removes it.
Future<void> editPlace(BuildContext context, Place place) =>
    _open(context, place, saved: true);

Future<void> _open(BuildContext context, Place place, {bool saved = false}) {
  final draft = _Draft(place);
  return showGSheet<void>(
    context,
    title: streetOf(place),
    builder: (_) => _PlaceForm(draft: draft, saved: saved),
    footer: (context) => GButton(
      saved
          ? context.tr('Save', 'Speichern')
          : context.tr('Deliver here', 'Hierhin liefern'),
      onPressed: () {
        final store = GryffScope.read(context);
        final changed = draft.result;
        store.update(() {
          final i = store.places.indexWhere((p) => p.line == place.line);
          i < 0 ? store.places.add(changed) : store.places[i] = changed;
          if (!saved || store.address.line == place.line) {
            store.address = changed;
          }
        });
        Navigator.of(context).pop();
      },
    ),
  );
}

class _Draft {
  _Draft(this.place) : hint = place.hint, label = place.label;

  final Place place;
  String hint;
  Txt? label;

  Place get result => Place(
    line: place.line,
    postcode: place.postcode,
    position: place.position,
    label: label,
    hint: hint.trim(),
  );
}

const _labels = [
  Txt('Home', 'Zuhause'),
  Txt('Work', 'Arbeit'),
  Txt('Friends', 'Freunde'),
];

class _PlaceForm extends StatefulWidget {
  const _PlaceForm({required this.draft, required this.saved});

  final _Draft draft;
  final bool saved;

  @override
  State<_PlaceForm> createState() => _PlaceFormState();
}

class _PlaceFormState extends State<_PlaceForm> {
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final store = GryffScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(townOf(draft.place), style: GText.body.secondary(context)),
        const SizedBox(height: GSpace.m),
        ClipRRect(
          borderRadius: GRadius.cardAll,
          child: SizedBox(
            height: 132,
            child: GryffMap(
              center: draft.place.position,
              zoom: 16,
              interactive: false,
              layers: [
                PinLayer(pins: [homePin(draft.place.position)]),
              ],
            ),
          ),
        ),
        const SizedBox(height: GSpace.side),
        GField(
          label: context.tr(
            'Floor, door code, name on the bell',
            'Stock, Türcode, Name an der Klingel',
          ),
          hint: context.tr('3rd floor, code 1234', '3. Stock, Code 1234'),
          help: context.tr(
            'Whoever brings your food sees this.',
            'Wer dein Essen bringt, sieht das.',
          ),
          initialValue: hintOf(context, draft.place),
          onChanged: (value) => draft.hint = value,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: GSpace.l),
        Text(context.tr('Save as', 'Speichern als'), style: GText.smallStrong),
        Wrap(
          spacing: 8,
          children: [
            for (final label in _labels)
              GChip(
                label.of(context),
                selected: draft.label?.en == label.en,
                onTap: () => setState(
                  () =>
                      draft.label = draft.label?.en == label.en ? null : label,
                ),
              ),
          ],
        ),
        if (widget.saved && store.address.line != draft.place.line)
          Align(
            alignment: Alignment.centerLeft,
            child: GTextAction(
              context.tr('Remove this place', 'Diesen Ort löschen'),
              onTap: () {
                store.update(
                  () => store.places.removeWhere(
                    (p) => p.line == draft.place.line,
                  ),
                );
                Navigator.of(context).pop();
              },
            ),
          ),
      ],
    );
  }
}
