# Gryff

Food delivery for local restaurants in Basel. One Flutter app for Android and iOS with three roles:

- **Customer**: find a restaurant, order, follow the courier live on the map.
- **Restaurant**: take orders and decide by hand who delivers, the own team or a Gryff partner.
- **Courier**: get an offer, accept or decline, pick up, deliver, see earnings.

This is an MVP mock. There is no server, no real payment and no real GPS. All three roles share one state on
the phone, so an order placed as a customer shows up at the restaurant and then at the courier.
Roles nobody is playing act by themselves, and time runs 12 times faster. Both can be changed in the demo settings.

## Run it

Flutter 3.50.4 (stable).

```bash
flutter pub get
flutter run
```

iPhone and TestFlight: see [docs/IOS.md](docs/IOS.md).

## Look around

- [docs/DESIGN.md](docs/DESIGN.md): the look, and why
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): folders, order life cycle, data formats
- `lib/core/pricing.dart`: every fee in one place, all placeholders

```bash
flutter analyze
flutter test
```

## What is real and what is not

- Kiatoria is a real restaurant with its public menu. Allergens and origin are not confirmed yet, and the app says so.
- The other 14 restaurants, all couriers and all customers are made up.
- The plate pictures are AI-made placeholders, to be replaced by the restaurants' own photos.
- Prices, fees and courier pay are placeholders.

## Credits

Map data © OpenStreetMap contributors (ODbL), map schema © OpenMapTiles, tiles from OpenFreeMap.
Typeface Archivo by Omnibus-Type (SIL Open Font License, see `assets/fonts/OFL.txt`).
