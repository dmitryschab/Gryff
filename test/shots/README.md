# Screenshots without a phone

These tests render screens with the real fonts and pictures and write PNG files
to `build/shots/`. Open the PNG files and judge them by eye.

Git Bash, from the project folder:

```sh
# one file, a few seconds
/c/dev/flutter-3.50.4/bin/flutter.bat test --no-pub --no-test-assets test/shots/kit_shots_test.dart

# only the tests with this text in their name
/c/dev/flutter-3.50.4/bin/flutter.bat test --no-pub --no-test-assets test/shots/kit_shots_test.dart --plain-name "role picker"
```

`--no-test-assets` matters: Flutter then does not rebuild the shared asset folder,
so several people can run tests at once. The harness reads fonts, pictures and data
straight from the project folder.

## A shot of your screen

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:gryff/core/format.dart';

import 'harness.dart';

void main() {
  setUpAll(loadAppFonts);
  testWidgets('home', (tester) async {
    await shoot(
      tester,
      'client_home_de',
      const HomeScreen(),
      lang: Lang.de,
      wrap: (child) => GryffScope(store: store, child: child),
      act: () async {
        await tester.tap(find.text('Sushi'));
        await pumpFor(tester, const Duration(milliseconds: 400));
      },
    );
    await snap(tester, 'client_home_de_later');
  });
}
```

- `shoot` options: `size` (412 x 915), `dpr` (2), `lang`, `dark`, `settle`, `textScale`,
  `reduceMotion`, `safe` (system bars), `wrap` (above the navigator), `act`.
- Use `pumpFor`, not `pumpAndSettle`: a running order animates for ever.
- `CountdownRing` reads the real clock once, then follows the time of the test.
- Always look at a German shot at `Size(360, 640)` with `textScale: 1.3` too.
- An overflow fails the test. Give every file name its own prefix.
