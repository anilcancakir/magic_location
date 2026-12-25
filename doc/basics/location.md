# Location

Read where the person stands once, after they asked for it: `Whereabouts.read` asks for the permission, reads one position, approximate unless you ask for a precise one, and stops.

- [Quick Reference](#quick-reference)
- [Reading](#reading)
- [Precise Readings](#precise-readings)
- [Answers](#answers)
- [Status](#status)
- [Timeout and Recent Positions](#timeout-and-recent-positions)
- [Settings](#settings)
- [Privacy](#privacy)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="quick-reference"></a>
## Quick Reference

| Member | Returns | Meaning |
|:-------|:--------|:--------|
| `Whereabouts.read({timeout, maxAge, precise, purposeKey})` | `Future<LocationReading>` | One position, or why there is none. Asks for the permission when it was never answered. `timeout` defaults to 15 seconds, `maxAge` to 2 minutes, `precise` to `false`, `purposeKey` to none. |
| `Whereabouts.status()` | `Future<LocationStatus>` | What a `read` would meet now, without a dialogue and without reading a position. |
| `LocationFound.rounded(decimals)` | `LocationFound` | The same position with `latitude` and `longitude` rounded. |
| `Whereabouts.openSettings()` | `Future<bool>` | Opens the app's page in the phone's settings; whether it opened. |
| `Whereabouts.fake(answer)` | `FakeWhereabouts` | Replaces the device in a test until `Whereabouts.unfake()`. |

<a name="reading"></a>
## Reading

```dart
import 'package:magic_location/magic_location.dart';

Future<void> showNearby({
  required void Function(double latitude, double longitude) search,
  required void Function() askForTheCity,
}) async {
  switch (await Whereabouts.read()) {
    case LocationFound(:final latitude, :final longitude):
      search(latitude, longitude);
    case LocationMissing.refusedForGood:
      await Whereabouts.openSettings();
    case LocationMissing():
      askForTheCity();
  }
}
```

Call it from something the person did, such as a "near me" button. The package asks for the location while the app is in use only, never in the background.

`LocationFound` carries these:

| Field | Meaning |
|:------|:--------|
| `latitude`, `longitude` | WGS 84 degrees |
| `accuracyMeters` | The radius in metres the device says the position is within |
| `age` | How old the position was when the read answered. A recent position that answers because of `maxAge` shows it here |
| `isMocked` | Whether the device says that software supplied the position instead of its own location service, `null` where the platform cannot say |

`isMocked` is a hint, not proof. Android reports a position from a mock provider, iOS flags only positions simulated by software through Core Location, and on the web it is always `null`.

`rounded(3)` rounds the coordinates to about 100 m, for example before they leave the device. It leaves `accuracyMeters` as the device said it about the position before rounding, and keeps `age` and `isMocked`. A number of decimals outside 0 to 20 throws a `RangeError`:

```dart
import 'package:magic_location/magic_location.dart';

Future<LocationFound?> forSearch() async => switch (await Whereabouts.read()) {
  final LocationFound found => found.rounded(3),
  LocationMissing() => null,
};
```

<a name="precise-readings"></a>
## Precise Readings

Pass `precise: true` when the metres matter, for example to put a new place on a map. It asks for a position within about 100 m:

```dart
import 'package:magic_location/magic_location.dart';

Future<void> placeHere(
  void Function(double latitude, double longitude) place,
) async {
  final LocationReading reading = await Whereabouts.read(precise: true);
  if (reading is LocationFound && reading.accuracyMeters <= 100) {
    place(reading.latitude, reading.longitude);
  }
}
```

On Android the app declares the permission in its own `android/app/src/main/AndroidManifest.xml`; the package declares the approximate one only, and a precise read without this line throws a `StateError`:

```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
```

| Platform | What a precise read does |
|:---------|:-------------------------|
| Android | Asks for the precise and the approximate permission together. A person who granted the approximate one earlier is offered the upgrade at most once per installation; after that, and after turning it down, the read answers the approximate position. With the precise permission, an answer coarser than 100 m is held back while GPS is asked; the read answers it when GPS finds nothing better or `timeout` passes, so indoors a precise read can take the whole `timeout` |
| iOS | Searches to about 100 m. With precise location off, the read asks for it for now when it passes a `purposeKey`, and otherwise answers the reduced position |
| Web | Reads with `enableHighAccuracy` and takes no cached position |

A known position answers a precise read only when it is within 100 m. A person can always give less than you ask, so check `accuracyMeters`.

On iOS, `purposeKey` names a text under `NSLocationTemporaryUsageDescriptionDictionary` in `Info.plist` (see [Installation](../getting-started/installation.md#ios)), which the system shows when it asks:

```dart
import 'package:magic_location/magic_location.dart';

Future<LocationReading> exactSpot() =>
    Whereabouts.read(precise: true, purposeKey: 'newPlace');
```

A read without `purposeKey` never asks. A key that `Info.plist` does not list throws a `StateError`, and when the person declines, the read goes on with the approximate position. The grant is temporary and iOS decides how long it lasts. iOS asks again on each precise read with a key while the accuracy is reduced, where Android offers its upgrade once per installation, so pass the key only where the metres matter. Other platforms and coarse reads ignore it.

<a name="answers"></a>
## Answers

| Answer | When | What to do |
|:-------|:-----|:-----------|
| `LocationFound` | A position was read | Use it |
| `LocationMissing.refused` | The person said no and the system asks again | Say why you want it; the next `read` asks again |
| `LocationMissing.refusedForGood` | The person said no and the system will not ask again | Offer `Whereabouts.openSettings()` |
| `LocationMissing.switchedOff` | Location services are off for the whole device | Say so. The person turns them on in the phone's settings |
| `LocationMissing.unavailable` | No position this time: no signal, no answer within `timeout`, the app not on screen, or a permission dialogue the system dropped (the next `read` asks again) | Offer another try, and another way such as choosing a city |
| `LocationMissing.unsupported` | No position however often you read: Windows, macOS, Linux and tvOS, a device without location hardware, a restriction on iOS (Screen Time, a managed device), a browser without geolocation, or a page that is not on `https` or `localhost` | Offer another way only, and take the "near me" button away |

How a refusal reads on each platform:

| Platform | `refused` | `refusedForGood` |
|:---------|:----------|:-----------------|
| iOS | Never: iOS does not ask twice | Any refusal |
| Android | A first refusal, or a dialogue closed without an answer | A second refusal |
| Web | A prompt closed without an answer | The site is blocked |

`read` never throws for these. It throws a `StateError` for a setup mistake: an `Info.plist` without `NSLocationWhenInUseUsageDescription` or without the `purposeKey` the read passes, an Android manifest that removed the location permission, or a precise read without `ACCESS_FINE_LOCATION` in it. A permission that an `android:maxSdkVersion` drops counts as missing too, see [Installation](../getting-started/installation.md#android).

<a name="status"></a>
## Status

`Whereabouts.status()` says what a `read` would meet now. It shows no dialogue and reads no position, so it can run when a screen opens, to label a button or to hide it:

```dart
import 'package:magic_location/magic_location.dart';

Future<String> buttonLabel() async {
  return switch (await Whereabouts.status()) {
    LocationStatus.precise || LocationStatus.approximate => 'Near me',
    LocationStatus.askable => 'Use my location',
    LocationStatus.refusedForGood => 'Location is not allowed',
    LocationStatus.switchedOff => 'Location services are off',
    LocationStatus.unsupported => 'Choose a city',
  };
}
```

| `LocationStatus` | Android | iOS | Web |
|:-----------------|:--------|:----|:----|
| `precise` | `ACCESS_FINE_LOCATION` is granted | Granted with precise location on | Never |
| `approximate` | Only the approximate permission is granted | Granted with reduced accuracy | Granted, however precise |
| `askable` | Never asked, a first refusal or a dialogue closed without an answer; without an activity, anything not granted | Never asked | The browser would prompt, or has no Permissions API |
| `refusedForGood` | A second refusal | Any refusal | The site is blocked |
| `switchedOff` | Location services are off | Location services are off | Never: a browser does not say |
| `unsupported` | No location hardware | A restriction (Screen Time, a managed device) | No geolocation, or a page that is not secure |

Windows, macOS, Linux and tvOS answer `unsupported`. `askable` means that the next `read` may show the system's dialogue, not that it will. `approximate` does not rule out a dialogue on a precise read: Android may offer the upgrade, and iOS asks when the read passes a `purposeKey`. `status` never throws for a setup mistake; `read` does. Nothing tells the app when the person changes a setting, so ask again when they come back.

On Android `refusedForGood` can be out of date: a person who picks "Ask every time" in the settings after two refusals is asked again, but the system does not tell the app before it asks. So call `read` on a tap whatever the status is, and offer the settings when `read` itself answers `LocationMissing.refusedForGood`.

<a name="timeout-and-recent-positions"></a>
## Timeout and Recent Positions

A position the device already knows and that is younger than `maxAge` answers at once, without a new search, and its `age` says how old it was. Pass `Duration.zero` to always start a search. Android itself may still answer that search with a position it took a moment before, up to 30 seconds old (10 seconds below Android 12), and the package cannot turn that off:

```dart
import 'package:magic_location/magic_location.dart';

Future<LocationReading> newReading() => Whereabouts.read(
  timeout: const Duration(seconds: 8),
  maxAge: Duration.zero,
);
```

`timeout` is how long the search may take. When it passes, the read answers `unavailable`, or on Android the coarser position that a precise search held back. The time the person takes over the permission dialogue does not count.

Calls that overlap share one reading, with the arguments of the first, except that a precise call never takes the position of a coarse one: it reads after it, unless the coarse one ended refused, unsupported or with location services off. A call while the permission dialogue is open waits for it. A search ends as `unavailable` when the app leaves the screen, whatever it has found by then.

On the web, a browser may hide its prompt without an answer, and that `read` then stays open. A call made later than `timeout` does not join it and starts a read of its own, so let the person tap again instead of blocking the button until the first read answers.

<a name="settings"></a>
## Settings

`Whereabouts.openSettings()` opens the app's own page, where a refused permission is turned back on. It answers false on the web, on desktop and on tvOS. That page has no switch for the device-wide location services, so for `switchedOff` tell the person where it is.

When the person comes back, read again: nothing is told to the app when the setting changes.

<a name="privacy"></a>
## Privacy

The package logs nothing, not even in debug builds, keeps no position and tracks nothing. On Android it uses the platform's `LocationManager`, not Google Play services. `LocationFound` prints no coordinates, so it cannot put a position in a log by accident; what the app does with `latitude` and `longitude` is the app's to declare in its privacy labels.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Calling `read` when the app starts | Call it from a tap: the permission prompt needs a reason the person can see |
| Treating `accuracyMeters` as fine | Approximate permissions give kilometres on Android; search around the position, do not pin it |
| Reading `precise: true` without the Android manifest line | Add `ACCESS_FINE_LOCATION` to the app's manifest |
| Expecting `precise: true` to guarantee metres | The person may grant the approximate location only; check `accuracyMeters` |
| Passing `purposeKey` on every read | iOS asks again on each precise one while the accuracy is reduced; pass it where the metres matter |
| Taking `isMocked` as proof either way | It is a hint; `false` and `null` do not show that a position is real |
| Sending the person to the settings for `refused` | The system still asks: call `read` again when they tap |
| Expecting `timeout` to limit the dialogue | It limits the search only |

<a name="related-documentation"></a>
## Related Documentation

- [Installation](../getting-started/installation.md): setup per platform.
- [Testing](../guides/testing.md): faking `Whereabouts` in a test.
