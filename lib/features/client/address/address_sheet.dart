import '../../../core/format.dart';
import '../../../core/geo/basel_geo.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../common/labels.dart';
import 'map_pick_page.dart';
import 'place_sheet.dart';

/// Lets the customer choose where the food goes: a saved place, an address
/// or a point on the map.
Future<void> chooseAddress(BuildContext context) async {
  final choice = await showGSheet<_Choice>(
    context,
    title: context.tr('Where to?', 'Wohin?'),
    padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
    builder: (_) => const _AddressPicker(),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _Saved(:final place):
      GryffScope.read(context).setAddress(place);
    case _Edit(:final place):
      await editPlace(context, place);
    case _Found(:final hit):
      await newPlace(context, hit);
    case _OnMap():
      await pickOnMap(context);
  }
}

/// Point on the map first, then floor and door code.
Future<void> pickOnMap(BuildContext context) async {
  final hit = await Navigator.of(context).push<AddressHit>(
    MaterialPageRoute(
      builder: (_) =>
          MapPickPage(start: GryffScope.read(context).address.position),
    ),
  );
  if (hit != null && context.mounted) await newPlace(context, hit);
}

sealed class _Choice {}

class _Saved extends _Choice {
  _Saved(this.place);
  final Place place;
}

class _Edit extends _Choice {
  _Edit(this.place);
  final Place place;
}

class _Found extends _Choice {
  _Found(this.hit);
  final AddressHit hit;
}

class _OnMap extends _Choice {}

class _AddressPicker extends StatefulWidget {
  const _AddressPicker();

  @override
  State<_AddressPicker> createState() => _AddressPickerState();
}

class _AddressPickerState extends State<_AddressPicker> {
  String _query = '';

  void _pick(_Choice choice) => Navigator.of(context).pop(choice);

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final searching = _query.trim().length >= 2;
    final hits = searching ? store.geo.searchAddress(_query) : <AddressHit>[];
    return ConstrainedBox(
      // Keeps its height while the list below the field changes.
      constraints: BoxConstraints(
        minHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: GField(
              hint: context.tr('Street and number', 'Strasse und Nummer'),
              icon: Icons.search_rounded,
              onChanged: (value) => setState(() => _query = value),
              keyboardType: TextInputType.streetAddress,
              textCapitalization: TextCapitalization.words,
            ),
          ),
          if (searching) ...[
            for (final hit in hits)
              GRow(
                icon: Icons.place_outlined,
                title: '${hit.street} ${hit.number}'.trim(),
                subtitle: '${hit.postcode} Basel',
                onTap: () => _pick(_Found(hit)),
              ),
            if (hits.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  context.tr(
                    'We cannot find “${_query.trim()}” in Basel. Check the spelling or set the pin on the map.',
                    '«${_query.trim()}» finden wir in Basel nicht. Prüf die Schreibweise oder setz den Punkt auf der Karte.',
                  ),
                  style: GText.body.secondary(context),
                ),
              ),
          ],
          GRow(
            icon: Icons.my_location_rounded,
            title: context.tr('Pick on the map', 'Auf der Karte wählen'),
            onTap: () => _pick(_OnMap()),
          ),
          if (!searching) ...[
            SectionHeader(
              context.tr('Saved places', 'Gespeicherte Orte'),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            ),
            for (final place in store.places) _saved(store, place),
          ],
        ],
      ),
    );
  }

  Widget _saved(GryffStore store, Place place) {
    final chosen = place.line == store.address.line;
    final label = place.label?.of(context);
    return Row(
      children: [
        Expanded(
          child: GRadioRow(
            title: label ?? streetOf(place),
            subtitle: [
              if (label != null) streetOf(place),
              if (place.hint.isNotEmpty) hintOf(context, place),
            ].join('\n'),
            selected: chosen,
            onTap: () => _pick(_Saved(place)),
          ),
        ),
        GIconButton(
          Icons.edit_outlined,
          label: context.tr(
            'Change ${label ?? streetOf(place)}',
            '${label ?? streetOf(place)} ändern',
          ),
          onPressed: () => _pick(_Edit(place)),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
