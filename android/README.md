# SafeZone AR for Android

The native Android version of SafeZone AR: Kotlin, Jetpack Compose, ARCore, and an OpenGL ES renderer.
It has the same screens, safety rules, earthquake physics, and 16 languages as the iOS app.

## Build

Needs JDK 21 and an Android Studio that supports Android Gradle Plugin 9.1 (or only the command line).
Android 8.0 (API 26) and later.

```bash
./gradlew :app:assembleDebug
```

```bash
./gradlew :app:testDebugUnitTest
```

Add `-Pscreens` to the test command to keep a picture of every screen in `app/build/screens`.

Release builds are signed when `keystore.properties` exists next to this file, with `storeFile`,
`storePassword`, `keyAlias`, and `keyPassword`. It is ignored by git.

Purchases need RevenueCat's key for the Google Play app, as the Gradle property
`revenueCatGoogleKey` (in `~/.gradle/gradle.properties`, for example). Without it, debug builds use
RevenueCat's Test Store and release builds say that purchases aren't available.

## Where things are

| Folder | What it holds |
| --- | --- |
| `model`, `data` | Rooms, answers, and settings. Room database and SharedPreferences |
| `safety` | Protection spots, hazards, and the questions about them |
| `simulation` | The earthquake physics. `QuakeReferenceTest` compares it with the iOS results |
| `features` | One package per part of the app |
| `gl` | The 3D and AR renderer |
| `system` | Home screen widgets and the Quick Settings tile |
| `services` | Purchases, haptics, sound, flashlight, location, sharing |
| `strings` (next to `app`) | Turns the iOS string catalogs into Android resources |

## Texts

The iOS app's string catalogs are the source. Code uses the English text with `tr("…")` or
`trn("…", count)`, and this rewrites it to a resource and generates `strings.xml` for every language:

```bash
python3 strings/sync.py
```

Texts that exist only on Android are in `strings/android_strings.json`. The script lists any
language that is missing.

## How iOS services map to Android

| iOS | Android |
| --- | --- |
| RoomPlan with LiDAR | ARCore: the user marks corners, windows, doors, and furniture. Phones without ARCore draw the room |
| ARKit world map | Marking two corners lines the saved room up again |
| RealityKit | OpenGL ES 3 renderer in `gl` |
| SwiftData | Room |
| StoreKit, RevenueCat | Google Play Billing through RevenueCat. Google Play has no family sharing for purchases, so the Family plans aren't offered |
| WidgetKit | App widgets |
| Siri, App Intents, quick actions | App shortcuts and a Quick Settings tile |
| Messages, Contacts | The user's messaging app and the system contact picker |
| Core Location, Core Haptics, AVAudioEngine | LocationManager, VibrationEffect, AudioTrack |
| App Store reviews | Google Play In-App Review |

Room scans, contacts, and answers stay on the phone. They are left out of cloud backups.
