---
name: magic-location
description: "Read one position, approximate or precise, on Android, iOS and the web through the Whereabouts facade, with the location permission handled and its status readable, and fake it in tests."
version: 1.1.0
when_to_use: "Use when code imports package:magic_location, touches Whereabouts, LocationReading, LocationStatus or FakeWhereabouts, or an app needs 'near me', the user's city or a one-off location reading."
---

# magic_location

One reading of where the person stands, approximate unless the app asks for a precise one, for a Flutter app on Android, iOS and the web. The `Whereabouts` facade asks for the permission, reads one position and stops, or answers why it cannot; `Whereabouts.status` says where the permission stands without asking. `Whereabouts.fake` replaces the device in a test.

This skill covers `magic_location` only: no tracking, no background, no geocoding, no maps, no geofences. The Magic framework is the `magic-framework` skill; this package takes only the tvOS check from `magic`, so the app needs no provider and no Magic boot.

## Install

```bash
flutter pub add magic_location
```

Requires Dart >=3.13 and Flutter >=3.47. Import only the barrel, `package:magic_location/magic_location.dart`. There is no provider and no config.

1. iOS: add `NSLocationWhenInUseUsageDescription` to `ios/Runner/Info.plist`, in the app's own words.
2. Leave the Android manifest alone for a default read: the package brings `ACCESS_COARSE_LOCATION` and the optional location features. Only an app that reads with `precise: true` adds `ACCESS_FINE_LOCATION` to its own manifest.
3. CocoaPods only: the app adds `app_settings: ^7.0.0`, because `magic` needs a podspec.
4. iOS with a `purposeKey` (rule 6): add `NSLocationTemporaryUsageDescriptionDictionary` to `Info.plist`, with a text under each key the app passes.

## Rules

1. Call `Whereabouts.read` from something the person did (a "near me" button), never at start.
2. Switch over the sealed `LocationReading`: `LocationFound`, `LocationMissing.refused`, `refusedForGood`, `switchedOff`, `unavailable`, `unsupported`.
3. `refused`: explain and let the person tap again; `read` asks again. `refusedForGood`: offer `Whereabouts.openSettings()`, then read again when the person is back. `switchedOff`: say that location services are off; the app's settings page has no switch for them. `unavailable` (no signal, no answer in time, the app left the screen): offer another try. `unsupported` (no location hardware, an iOS restriction, an insecure page, desktop or tvOS): no retry helps, so offer another way, such as choosing a city.
4. iOS never answers `refused`: any refusal is `refusedForGood`.
5. Do not treat a position as precise without reading `accuracyMeters`. A default Android read is within a few kilometres at most places (Android 17 sizes the area by population density, so it can be larger where few people live), and a person who grants an approximate location is within kilometres on a precise read too. Pass `precise: true` (about 100 m) only where the metres matter, such as putting a new place on a map. Android offers an earlier approximate grant the upgrade once per installation.
6. `read(precise: true, purposeKey: ...)` asks an iOS person with reduced accuracy for the precise location, temporarily, with the text `Info.plist` holds under that key. iOS asks again on each such read while the accuracy is reduced, so pass it only where the metres matter. Declined, the read still answers the approximate position. Null never asks; other platforms ignore it.
7. Pass `maxAge: Duration.zero` when a position of the last minutes is not good enough; Android itself may still answer with one up to 30 seconds old. `LocationFound.age` says how old the answer was. Keep the default `timeout` of 15 seconds unless the screen needs less; a precise read indoors on Android can take all of it before it answers its coarser position.
8. `Whereabouts.status()` answers `LocationStatus` without a dialogue or a position: `precise`, `approximate` (always this on a granted web permission), `askable` (the next `read` may show the dialogue), `refusedForGood`, `switchedOff`, `unsupported`. Use it to label or hide a button, also at start, and still call `read` on the tap: on Android `refusedForGood` can be out of date after "Ask every time" in the settings. `approximate` does not rule out a dialogue on a precise read, and it never throws for a setup mistake.
9. `LocationFound.isMocked` is a hint, not proof (iOS flags only software simulation through Core Location, the web always answers null). `rounded(3)` rounds the coordinates to about 100 m and keeps `accuracyMeters`.
10. `read` throws a `StateError` only for a setup mistake (including a precise read without `ACCESS_FINE_LOCATION`, or a `purposeKey` that `Info.plist` does not list). Do not catch it; fix the manifest or `Info.plist`. When the permission is declared and it still throws, another package's manifest merged an `android:maxSdkVersion` onto it: add `tools:remove="android:maxSdkVersion"` to the app's line.
11. Do not log the position, and declare what the app does with it in the store's privacy labels.

## Testing

Call `final whereabouts = Whereabouts.fake(answer);` and put the device back with `Whereabouts.unfake()` in `tearDown`: the fake is a static that `Magic.flush()` does not clear. Change `whereabouts.answer` between calls, set `opensSettings` and `currentStatus` (what `status` answers, `askable` at first), assert with `assertRead()`, `assertPreciseRead()`, `assertNothingRead()`, `assertSettingsOpened()`, or read `readCount` (not moved by `status`), `lastReadWasPrecise`, `lastPurposeKey` and `openSettingsCount`. `isMocked` takes part in `==`, `age` does not.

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
