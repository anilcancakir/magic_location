<p align="center">
  <img src="https://raw.githubusercontent.com/anilcancakir/magic_location/master/.github/logo.png" width="120" alt="Magic Location logo" />
</p>

<h1 align="center">Magic Location</h1>

<p align="center">
  <strong>Ask where the person stands, once, when they ask for something near them.</strong><br/>
  The <code>Whereabouts</code> facade handles the permission and reads one position, approximate unless you ask for a precise one, on Android, iOS and the web, or says why it cannot, and comes with a fake for tests.
</p>

<p align="center">
  <a href="https://pub.dev/packages/magic_location"><img src="https://img.shields.io/pub/v/magic_location.svg" alt="pub package"></a>
  <a href="https://github.com/anilcancakir/magic_location/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/anilcancakir/magic_location/ci.yml?branch=master&label=CI" alt="CI"></a>
  <a href="https://codecov.io/gh/anilcancakir/magic_location"><img src="https://codecov.io/gh/anilcancakir/magic_location/graph/badge.svg" alt="codecov"></a>
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://pub.dev/packages/magic_location/score"><img src="https://img.shields.io/pub/points/magic_location" alt="pub points"></a>
</p>

<p align="center">
  <a href="https://anilcancakir.com/magic/docs/location">Documentation</a> ·
  <a href="https://pub.dev/packages/magic_location">pub.dev</a> ·
  <a href="https://github.com/anilcancakir/magic_location/issues">Issues</a>
</p>

## At a glance

| Fact | Value |
|---|---|
| Package | [`magic_location`](https://pub.dev/packages/magic_location) |
| Install | `flutter pub add magic_location`, then the usage string on iOS |
| Import | `package:magic_location/magic_location.dart` |
| Entry points | `Whereabouts` (facade), `LocationReading` (`LocationFound`, `LocationMissing`), `LocationStatus`, `FakeWhereabouts` (what `Whereabouts.fake` returns) |
| Platforms | Android, iOS 15.0 and later, and the web. Other platforms build and answer "unsupported". |
| Requires | Dart >=3.13, Flutter >=3.47. The app does not have to be a Magic app: there is no provider to register and no Magic boot to wait for. |
| Dependencies | `magic` (the tvOS check), `web` (the browser), `dowel` (runs the installer). `magic` brings its own, such as `go_router`, `dio` and `flutter_secure_storage`, and their versions must fit the app's |
| License | MIT |

## Install

```bash
flutter pub add magic_location
```

On iOS, say in `ios/Runner/Info.plist` why the app reads the location:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Your location shows what is near you.</string>
```

Android needs nothing: the approximate location permission is in the package's own manifest, which Gradle merges into the app. In a Magic app, `dart run magic:dowel plugin:install magic_location` prints these steps.

## Read

```dart
import 'package:magic_location/magic_location.dart';

Future<String> whereAmI() async {
  return switch (await Whereabouts.read()) {
    LocationFound(:final latitude, :final longitude, :final accuracyMeters) =>
      '$latitude, $longitude within ${accuracyMeters.round()} m',
    LocationMissing.refused => 'Not without your permission.',
    LocationMissing.refusedForGood => 'Turn it on in the settings.',
    LocationMissing.switchedOff => 'Location services are off.',
    LocationMissing.unavailable => 'No position this time, try again.',
    LocationMissing.unsupported => 'Not available here.',
  };
}
```

`read` asks for the permission when it was never answered (while the app is in use only), reads one position and stops. A recent position younger than `maxAge` (2 minutes) answers at once, the search is bounded by `timeout` (15 seconds), and calls that overlap share one reading. Nothing is tracked and nothing runs in the background.

A `LocationFound` has `latitude`, `longitude`, `accuracyMeters`, `age` (how old the position was when the read answered) and `isMocked` (whether the device says software supplied it: a hint, not proof, and null on the web). `rounded(3)` rounds the coordinates to about 100 m and leaves `accuracyMeters` as the device said it.

`read(precise: true)` asks for a position within about 100 m, for example to put a new place on a map. On Android, declare the permission in the app's own `android/app/src/main/AndroidManifest.xml` first, or the read throws a `StateError`:

```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
```

On iOS, a read that passes a `purposeKey` asks a person who allowed only the approximate location for the precise one, for now. The key names a text in `ios/Runner/Info.plist`:

```xml
<key>NSLocationTemporaryUsageDescriptionDictionary</key>
<dict>
  <key>newPlace</key>
  <string>The exact spot puts your new place in the right street.</string>
</dict>
```

```dart
import 'package:magic_location/magic_location.dart';

Future<LocationReading> exactSpot() =>
    Whereabouts.read(precise: true, purposeKey: 'newPlace');
```

Without a `purposeKey` iOS never asks. A key that `Info.plist` does not list throws a `StateError`, and a person who declines still gets the approximate position. The grant is temporary and iOS decides how long it lasts. iOS asks again on each precise read with a key while the accuracy is reduced, where Android offers its upgrade once per installation, so pass the key only where the metres matter.

A person may still grant the approximate location only, so read `accuracyMeters`. A default read asks Android for the approximate permission only: such a position is within a few kilometres at most places, and Android 17 sizes the area by population density, so it can be larger where few people live. On iOS a default read asks for about 100 m.

`Whereabouts.openSettings()` opens the app's page in the phone's settings for `refusedForGood`. It is not called `Location` because `magic` exports `package:timezone`, which has a `Location` of its own. The [location page](https://anilcancakir.com/magic/docs/location/basics/location) covers each answer per platform.

## Status

```dart
import 'package:magic_location/magic_location.dart';

Future<bool> canOfferNearMe() async =>
    await Whereabouts.status() != LocationStatus.unsupported;
```

`Whereabouts.status()` says what a `read` would meet now, without a dialogue and without reading a position: `precise`, `approximate`, `askable` (the next `read` may show the dialogue), `refusedForGood`, `switchedOff` or `unsupported`.

## Privacy

The package logs nothing, not even in debug builds, keeps no position and tracks nothing. It uses no Google Play services and no third-party location plugin: `LocationManager` on Android, `CLLocationManager` on iOS and `navigator.geolocation` on the web.

## Test

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_location/magic_location.dart';

void main() {
  tearDown(Whereabouts.unfake);

  test('an app without the location asks for a city', () async {
    final FakeWhereabouts whereabouts = Whereabouts.fake(
      LocationMissing.unsupported,
    );

    expect(await Whereabouts.read(), LocationMissing.unsupported);
    whereabouts.assertRead();
  });
}
```

The fake answers `status` from `currentStatus` and records the last `purposeKey` in `lastPurposeKey`. See the [testing guide](https://anilcancakir.com/magic/docs/location/guides/testing).

## For AI coding agents

| Do | Because |
|----|---------|
| Import only `package:magic_location/magic_location.dart` | Everything under `src/` is private. |
| Call `Whereabouts.read` from something the person did | The system prompt needs a visible reason. |
| Add `NSLocationWhenInUseUsageDescription` before the first run on iOS | Without it `read` throws a `StateError`. |
| Switch over all of `LocationReading` | Each `LocationMissing` asks for a different next step. |
| Call `openSettings` for `refusedForGood` only | For `refused` the system still asks, on the next `read`. |
| Do not treat `accuracyMeters` as fine | An approximate permission gives kilometres, on a precise read too. |
| Pass `precise: true` only where the metres matter | It asks the person for more, and Android needs `ACCESS_FINE_LOCATION` in the app's manifest. |
| Pass `purposeKey` only with such a read | iOS asks again on each one while the accuracy is reduced. |
| Use `status` to choose what to show | It shows no dialogue and reads no position. |
| Do not treat `isMocked` as proof | It is a hint, and null on the web. |

## Links

- [Documentation](https://anilcancakir.com/magic/docs/location/getting-started/installation): installation, `Whereabouts` and testing
- [API reference](https://pub.dev/documentation/magic_location/latest/)
- [llms.txt](llms.txt) and the [agent skill](skills/magic-location/SKILL.md) for AI coding agents: `npx skills add anilcancakir/magic_location`
- [Changelog](CHANGELOG.md)
- [Report an issue](https://github.com/anilcancakir/magic_location/issues)
- [Security policy](SECURITY.md)

## License

MIT, see [LICENSE](LICENSE). Built by [Anılcan Çakır](https://anilcancakir.com).
