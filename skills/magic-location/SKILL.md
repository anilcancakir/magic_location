---
name: magic-location
description: "Read one position, approximate or precise, on Android, iOS and the web through the Whereabouts facade, with the location permission handled, and fake it in tests."
version: 1.0.0
when_to_use: "Use when code imports package:magic_location, touches Whereabouts, LocationReading or FakeWhereabouts, or an app needs 'near me', the user's city or a one-off location reading."
---

# magic_location

One reading of where the person stands, approximate unless the app asks for a precise one, for a Flutter app on Android, iOS and the web. The `Whereabouts` facade asks for the permission, reads one position and stops, or answers why it cannot. `Whereabouts.fake` replaces the device in a test.

This skill covers `magic_location` only: no tracking, no background, no geocoding, no maps, no geofences. The Magic framework is the `magic-framework` skill; this package takes only the tvOS check from `magic`, so the app needs no provider and no Magic boot.

## Install

```bash
flutter pub add magic_location
```

Requires Dart >=3.13 and Flutter >=3.47. Import only the barrel, `package:magic_location/magic_location.dart`. There is no provider and no config.

1. iOS: add `NSLocationWhenInUseUsageDescription` to `ios/Runner/Info.plist`, in the app's own words.
2. Leave the Android manifest alone for a default read: the package brings `ACCESS_COARSE_LOCATION` and the optional location features. Only an app that reads with `precise: true` adds `ACCESS_FINE_LOCATION` to its own manifest.
3. CocoaPods only: the app adds `app_settings: ^7.0.0`, because `magic` needs a podspec.

## Rules

1. Call `Whereabouts.read` from something the person did (a "near me" button), never at start.
2. Switch over the sealed `LocationReading`: `LocationFound`, `LocationMissing.refused`, `refusedForGood`, `switchedOff`, `unavailable`, `unsupported`.
3. `refused`: explain and let the person tap again; `read` asks again. `refusedForGood`: offer `Whereabouts.openSettings()`, then read again when the person is back. `switchedOff`: say that location services are off; the app's settings page has no switch for them. `unavailable` (no signal, no answer in time, the app left the screen): offer another try. `unsupported` (no location hardware, an iOS restriction, an insecure page, desktop or tvOS): no retry helps, so offer another way, such as choosing a city.
4. iOS never answers `refused`: any refusal is `refusedForGood`.
5. Do not treat a position as precise without reading `accuracyMeters`. A default Android read is within about 2 km, and a person who grants an approximate location is within kilometers on a precise read too. Pass `precise: true` (about 100 m) only where the meters matter, such as putting a new place on a map. Android offers an earlier approximate grant the upgrade once per installation; iOS never asks for temporary full accuracy.
6. Pass `maxAge: Duration.zero` when a position of the last minutes is not good enough; Android itself may still answer with one up to 30 seconds old. Keep the default `timeout` of 15 seconds unless the screen needs less; a precise read indoors on Android can take all of it before it answers its coarser position.
7. `read` throws a `StateError` only for a setup mistake (including a precise read without `ACCESS_FINE_LOCATION`). Do not catch it; fix the manifest or `Info.plist`. When the permission is declared and it still throws, another package's manifest merged an `android:maxSdkVersion` onto it: add `tools:remove="android:maxSdkVersion"` to the app's line.
8. Do not log the position, and declare what the app does with it in the store's privacy labels.

## Testing

Call `final whereabouts = Whereabouts.fake(answer);` and put the device back with `Whereabouts.unfake()` in `tearDown`: the fake is a static that `Magic.flush()` does not clear. Change `whereabouts.answer` between calls, set `opensSettings`, assert with `assertRead()`, `assertPreciseRead()`, `assertNothingRead()`, `assertSettingsOpened()`, or read `readCount`, `lastReadWasPrecise` and `openSettingsCount`.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_location/magic_location.dart';

void main() {
  tearDown(Whereabouts.unfake);

  test('a refusal asks for a city', () async {
    Whereabouts.fake(LocationMissing.refused);

    expect(await Whereabouts.read(), LocationMissing.refused);
  });
}
```
