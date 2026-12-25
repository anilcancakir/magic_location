# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [1.0.0] - 2026-12-25

### Added

- **Initial release, 1.0.0.** `Whereabouts.read` answers one approximate reading of where the person stands on Android, iOS 15.0 and later and the web: a `LocationFound` with latitude, longitude and accuracy, or a `LocationMissing` that says `refused`, `refusedForGood`, `switchedOff` or `unavailable`. It asks for the permission while the app is in use only, never in the background. Requires Dart 3.13 and Flutter 3.47.
- `timeout` (15 seconds) bounds the search for a position, not the permission dialog; `maxAge` (2 minutes) lets a recent position answer at once; overlapping calls share one reading; a search ends when the app leaves the screen.
- `Whereabouts.openSettings`, which opens the app's page in the phone's settings.
- Native code of our own: `LocationManager` on Android (no Google Play services), `CLLocationManager.requestLocation` on iOS, `navigator.geolocation` on the web. Windows, macOS, Linux and tvOS answer `unavailable`. Nothing is logged.
- `Whereabouts.fake`, whose `FakeWhereabouts` answers what a test says and records what the app asked for.
- The Android manifest entries (`ACCESS_COARSE_LOCATION`, the location features as optional), merged into the app by Gradle.
- `install.yaml` for `dart run magic:dowel plugin:install magic_location`, which lists the usage string the app has to add.
