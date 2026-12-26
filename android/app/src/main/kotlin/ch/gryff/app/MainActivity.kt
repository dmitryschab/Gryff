package ch.gryff.app

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    /** "Back" on the first screen sends the app to the background, so a running demo survives. */
    override fun popSystemNavigator(): Boolean = moveTaskToBack(true)
}
