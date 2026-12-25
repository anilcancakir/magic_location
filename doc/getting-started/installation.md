# Installation

Add `magic_location` to a Flutter app, write the usage string of iOS and check what each platform gives.

- [Install](#install)
- [Requirements](#requirements)
- [iOS](#ios)
- [Android](#android)
- [Web](#web)
- [Related Documentation](#related-documentation)

<a name="install"></a>
## Install

```bash
flutter pub add magic_location
```

```dart
import 'package:magic_location/magic_location.dart';
```

The barrel is the only import; everything under `src/` is private. `Whereabouts` is a static facade: there is no provider to register and no config. In a Magic app you can also run the installer, which registers the package with dowel and prints the steps below:

```bash
dart run magic:dowel plugin:install magic_location
```

<a name="requirements"></a>
## Requirements

| Requirement | Value |
|:------------|:------|
| Dart | `>=3.13.0` |
| Flutter | `>=3.47.0` |
| Android | Every version Flutter supports, without Google Play services |
| iOS | 15.0 and later |
| Web | A secure context (`https` or `localhost`) |
| CocoaPods | Works for this package, but `magic` brings `app_settings`, which has no podspec from 8.0.0 on. An app that builds with a `Podfile` adds `app_settings: ^7.0.0` to its own dependencies. Swift Package Manager needs nothing |
| Dependencies | `magic` (the tvOS check), `web` and `dowel`, pulled in automatically. The app does not have to be a Magic app, but `magic` brings its own dependencies, such as `go_router`, `dio` and `flutter_secure_storage`, and their versions must fit the app's |

<a name="ios"></a>
## iOS

Say in `ios/Runner/Info.plist` why the app reads the location, in the app's own words:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Your location shows what is near you.</string>
```

The system shows it in its permission prompt, and never shows one without it: `Whereabouts.read` then throws a `StateError` that names the key. The installer does not write it, because the words are the app's. An app in more than one language translates it in `InfoPlist.strings`.

An app that wants iOS to ask a person who allowed only the approximate location for the precise one, on a [precise read](../basics/location.md#precise-readings), also writes why, under a key of its own that it passes as `purposeKey`:

```xml
<key>NSLocationTemporaryUsageDescriptionDictionary</key>
<dict>
  <key>newPlace</key>
  <string>The exact spot puts your new place in the right street.</string>
</dict>
```

A read that passes a key this dictionary does not list throws a `StateError`. Reads without a `purposeKey` need none of it.

The package asks for "while using the app" only. A person can give an approximate location instead of the precise one, and that counts as found.

<a name="android"></a>
## Android

Nothing to do for a default read. The package's own `AndroidManifest.xml` carries these entries, and Gradle merges them into the app:

| Entry | Why |
|:------|:----|
| `android.permission.ACCESS_COARSE_LOCATION` | The approximate location. Android asks the person at the first `Whereabouts.read`. |
| `android.hardware.location` and `.network`, not required | The permission alone would hide the app on Google Play from devices without a location service. |

A default read asks for the approximate permission only. An approximate position is within a few kilometres at most places, and Android 17 sizes the area by population density, so it can be larger where few people live: read `accuracyMeters`. An app that already holds `ACCESS_FINE_LOCATION` gets a finer one.

An app that reads with [`precise: true`](../basics/location.md#precise-readings) declares the precise permission in its own `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
```

Android drops a permission whose `android:maxSdkVersion` is below the phone's version, and `Whereabouts.read` then throws the `StateError` of a missing permission although the line is there. The attribute can also come from another package, such as one for Bluetooth, because Gradle merges its manifest into the app's. Look for it in the merged manifest (the "Merged Manifest" tab of Android Studio) and take it off in the app's own `AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission
        android:name="android.permission.ACCESS_FINE_LOCATION"
        tools:remove="android:maxSdkVersion"/>
</manifest>
```

<a name="web"></a>
## Web

`Whereabouts.read` uses `navigator.geolocation`, and the browser shows its own prompt. It works on `https` and on `localhost` only; an insecure page answers `LocationMissing.unsupported` without a prompt, and so do Windows, macOS, Linux and tvOS.

<a name="related-documentation"></a>
## Related Documentation

- [Location](../basics/location.md): reading, the answers and the settings.
- [Testing](../guides/testing.md): testing without a device.
