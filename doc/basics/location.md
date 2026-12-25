# Location

Read where the person stands once, after they asked for it: `Whereabouts.read` asks for the permission, reads one approximate position and stops.

- [Quick Reference](#quick-reference)
- [Reading](#reading)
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
| `Whereabouts.read({timeout, maxAge})` | `Future<LocationReading>` | One position, or why there is none. Asks for the permission when it was never answered. `timeout` defaults to 15 seconds, `maxAge` to 2 minutes. |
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

<a name="answers"></a>
## Answers

| Answer | When | What to do |
|:-------|:-----|:-----------|
| `LocationFound` | A position was read | Use it |
| `LocationMissing.refused` | The person said no and the system asks again | Say why you want it; the next `read` asks again |
| `LocationMissing.refusedForGood` | The person said no and the system will not ask again | Offer `Whereabouts.openSettings()` |
| `LocationMissing.switchedOff` | Location services are off for the whole device | Say so. The person turns them on in the phone's settings |
| `LocationMissing.unavailable` | No signal, no answer within `timeout`, no location hardware, a restriction (Screen Time, a managed device), the app not on screen, or an unsupported platform | Offer another way, such as choosing a city |

How a refusal reads on each platform:

| Platform | `refused` | `refusedForGood` |
|:---------|:----------|:-----------------|
| iOS | Never: iOS does not ask twice | Any refusal |
| Android | A first refusal, or a dialog closed without an answer | A second refusal |
| Web | A prompt closed without an answer | The site is blocked |

`read` never throws for these. It throws a `StateError` for a setup mistake: an `Info.plist` without `NSLocationWhenInUseUsageDescription`, or an Android manifest that removed the location permission.

<a name="timeout-and-recent-positions"></a>
## Timeout and Recent Positions

A position the device already knows and that is younger than `maxAge` answers at once, without a new search. Pass `Duration.zero` to always search:

```dart
import 'package:magic_location/magic_location.dart';

Future<LocationReading> freshReading() => Whereabouts.read(
  timeout: const Duration(seconds: 8),
  maxAge: Duration.zero,
);
```

`timeout` is how long the search may take, in `unavailable` when it passes. The time the person takes over the permission dialog does not count.

Calls that overlap share one reading, with the `timeout` and `maxAge` of the first. A call while the permission dialog is open waits for it. A search ends as `unavailable` when the app leaves the screen.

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
| Sending the person to the settings for `refused` | The system still asks: call `read` again when they tap |
| Expecting `timeout` to limit the dialog | It limits the search only |

<a name="related-documentation"></a>
## Related Documentation

- [Installation](../getting-started/installation.md): setup per platform.
- [Testing](../guides/testing.md): faking `Whereabouts` in a test.
