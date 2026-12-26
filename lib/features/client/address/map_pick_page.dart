import 'dart:async';

import '../../../core/format.dart';
import '../../../core/geo/basel_geo.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../../../ui/map/gryff_map.dart';
import 'pins.dart';

/// The pin stays in the middle and the map moves below it. Returns the
/// address under the pin.
class MapPickPage extends StatefulWidget {
  const MapPickPage({super.key, required this.start});

  final LatLng start;

  @override
  State<MapPickPage> createState() => _MapPickPageState();
}

class _MapPickPageState extends State<MapPickPage> {
  late AddressHit _hit = GryffScope.read(context).geo
      .nearestAddress(widget.start);
  Timer? _settle;
  bool _moving = false;

  void _moved(LatLng center, bool byHand) {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() {
        _moving = false;
        _hit = GryffScope.read(context).geo.nearestAddress(center);
      });
    });
    if (byHand && !_moving) setState(() => _moving = true);
  }

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                GryffMap(center: widget.start, zoom: 16, onMove: _moved),
                // The tip of the pin marks the middle of the map.
                IgnorePointer(
                  child: Center(
                    child: FractionalTranslation(
                      translation: const Offset(0, -0.5),
                      child: AnimatedSlide(
                        offset: Offset(0, _moving ? -0.18 : 0),
                        duration: const Duration(milliseconds: 140),
                        child: const SizedBox(
                          width: 52,
                          height: 64,
                          child: PinShape(
                            color: GColors.cobalt,
                            child: Icon(
                              Icons.home_rounded,
                              color: GColors.paper,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: GIconButton(
                      Icons.arrow_back_rounded,
                      kind: GIconButtonKind.floating,
                      label: context.tr('Back', 'Zurück'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          MapPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Move the map until the pin stands at your door.',
                    'Schieb die Karte, bis der Pin vor deiner Tür steht.',
                  ),
                  style: GText.small.secondary(context),
                ),
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${_hit.street} ${_hit.number}'.trim(),
                      maxLines: 1,
                      style: GText.title,
                    ),
                  ),
                ),
                Text('${_hit.postcode} Basel', style: GText.body),
                const SizedBox(height: GSpace.l),
                GButton(
                  context.tr('Use this address', 'Diese Adresse nehmen'),
                  onPressed: () => Navigator.of(context).pop(_hit),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
