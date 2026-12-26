# Gryff on an iPhone

Do this on the Mac. The app has no native plugins, so there is no CocoaPods step.
The iOS version was prepared on Windows. After every push GitHub builds it on a Mac, without signing, and starts it
on a simulated iPhone ([results](https://github.com/dmitryschab/Gryff/actions), the picture is at the end of a run's page).
It has **not run on a real iPhone yet**: step 4 is the first time.

## 1. Tools (once)

1. Install **Xcode** from the App Store, open it once and let it finish installing. Then:

   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   xcodebuild -downloadPlatform iOS
   ```

2. Install **Flutter 3.50.4**, the version this app was built with (Apple silicon Mac):

   ```bash
   mkdir -p ~/dev && cd ~/dev
   curl -LO https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_arm64_3.50.4-stable.zip
   unzip -q flutter_macos_arm64_3.50.4-stable.zip
   echo 'export PATH="$HOME/dev/flutter/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc
   ```

   On an Intel Mac use `flutter_macos_3.50.4-stable.zip`.

3. Check: `flutter doctor`. The line "Xcode" needs a green tick. Android and CocoaPods warnings do not matter here.

## 2. Code

```bash
git clone -b feat/gryff-mvp https://github.com/dmitryschab/Gryff.git
cd Gryff
flutter pub get
```

## 3. Simulator

```bash
open -a Simulator
flutter run
```

## 4. Your own iPhone

1. Connect the iPhone with a cable, tap "Trust". On the phone: Settings, Privacy & Security, Developer Mode, on.
2. Open the project: `open ios/Runner.xcworkspace`
3. In Xcode: Runner (left), target Runner, tab "Signing & Capabilities", tick "Automatically manage signing",
   choose your team. A free Apple ID works; the app then runs for 7 days.
4. If Xcode says the bundle identifier `ch.gryff.app` is taken, change it to something of your own.
5. Start it, in release mode so that it is smooth and also opens without the cable:

   ```bash
   flutter run --release
   ```

6. First start with a free Apple ID: Settings, General, VPN & Device Management, trust your certificate.

## 5. TestFlight, to send it to others

Needs the paid Apple Developer Program.

1. Create the app in App Store Connect with the same bundle identifier.
2. `flutter build ipa`
3. Upload `build/ios/ipa/*.ipa` with the app "Transporter" from the Mac App Store.
4. In App Store Connect, tab TestFlight, add testers.

For the next upload raise the number after the `+` in `pubspec.yaml` (`version: 0.1.0+2`).

## If something fails

| Message | Do this |
|---|---|
| "No profiles for 'ch.gryff.app' were found" | Step 4.3: choose a team |
| "Unable to find a destination" or no iPhone in the list | Unlock the phone, Developer Mode on, cable again, `flutter devices` |
| Strange build errors after switching branches | `flutter clean && flutter pub get` |
