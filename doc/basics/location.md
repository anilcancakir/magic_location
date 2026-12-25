# Location

Read where the person stands once, after they asked for it: `Whereabouts.read` asks for the permission, reads one position, approximate unless you ask for a precise one, and stops.

- [Quick Reference](#quick-reference)
- [Reading](#reading)
- [Precise Readings](#precise-readings)
- [Answers](#answers)
- [Timeout and Recent Positions](#timeout-and-recent-positions)
- [Settings](#settings)
- [Privacy](#privacy)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="quick-reference"></a>
## Quick Reference

| Member | Returns | Meaning |
|:-------|:--------|:--------|
| `Whereabouts.read({timeout, maxAge, precise})` | `Future<LocationReading>` | One position, or why there is none. Asks for the permission when it was never answered. `timeout` defaults to 15 seconds, `maxAge` to 2 minutes, `precise` to `false`. |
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

`LocationFound` has `latitude` and `longitude` in WGS 84 degrees and `accuracyMeters`, the radius the device says the position is within.

<a name="precise-readings"></a>
## Precise Readings

Pass `precise: true` when the meters matter, for example to put a new place on a map. It asks for a position within about 100 m:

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
| iOS | Searches to about 100 m. A person who turned precise location off gets the reduced position; the package never asks for temporary full accuracy |
| Web | Reads with `enableHighAccuracy` and takes no cached position |

A known position answers a precise read only when it is within 100 m. A person can always give less than you ask, so check `accuracyMeters`.

<a name="answers"></a>
## Answers

| Answer | When | What to do |
|:-------|:-----|:-----------|
| `LocationFound` | A position was read | Use it |
| `LocationMissing.refused` | The person said no and the system asks again | Say why you want it; the next `read` asks again |
| `LocationMissing.refusedForGood` | The person said no and the system will not ask again | Offer `Whereabouts.openSettings()` |
| `LocationMissing.switchedOff` | Location services are off for the whole device | Say so. The person turns them on in the phone's settings |
| `LocationMissing.unavailable` | No position this time: no signal, no answer within `timeout`, the app not on screen, or a permission dialog the system dropped (the next `read` asks again) | Offer another try, and another way such as choosing a city |
| `LocationMissing.unsupported` | No position however often you read: Windows, macOS, Linux and tvOS, a device without location hardware, a restriction on iOS (Screen Time, a managed device), a browser without geolocation, or a page that is not on `https` or `localhost` | Offer another way only, and take the "near me" button away |

How a refusal reads on each platform:

| Platform | `refused` | `refusedForGood` |
|:---------|:----------|:-----------------|
| iOS | Never: iOS does not ask twice | Any refusal |
| Android | A first refusal, or a dialog closed without an answer | A second refusal |
| Web | A prompt closed without an answer | The site is blocked |

`read` never throws for these. It throws a `StateError` for a setup mistake: an `Info.plist` without `NSLocationWhenInUseUsageDescription`, an Android manifest that removed the location permission, or a precise read without `ACCESS_FINE_LOCATION` in it. A permission that an `android:maxSdkVersion` drops counts as missing too, see [Installation](../getting-started/installation.md#android).

<a name="timeout-and-recent-positions"></a>
## Timeout and Recent Positions

A position the device already knows and that is younger than `maxAge` answers at once, without a new search. Pass `Duration.zero` to always start a search. Android itself may still answer that search with a position it took a moment before, up to 30 seconds old (10 seconds below Android 12), and the package cannot turn that off:

```dart
import 'package:magic_location/magic_location.dart';

Future<LocationReading> newReading() => Whereabouts.read(
  timeout: const Duration(seconds: 8),
  maxAge: Duration.zero,
);
```

`timeout` is how long the search may take. When it passes, the read answers `unavailable`, or on Android the coarser position that a precise search held back. The time the person takes over the permission dialog does not count.

Calls that overlap share one reading, with the arguments of the first, except that a precise call never takes the position of a coarse one: it reads after it, unless the coarse one ended refused, unsupported or with location services off. A call while the permission dialog is open waits for it. A search ends as `unavailable` when the app leaves the screen, whatever it has found by then.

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
| Treating `accuracyMeters` as fine | Approximate permissions give kilometers on Android; search around the position, do not pin it |
| Reading `precise: true` without the Android manifest line | Add `ACCESS_FINE_LOCATION` to the app's manifest |
| Expecting `precise: true` to guarantee meters | The person may grant the approximate location only; check `accuracyMeters` |
| Sending the person to the settings for `refused` | The system still asks: call `read` again when they tap |
| Expecting `timeout` to limit the dialog | It limits the search only |

<a name="related-documentation"></a>
## Related Documentation

- [Installation](../getting-started/installation.md): setup per platform.
- [Testing](../guides/testing.md): faking `Whereabouts` in a test.
