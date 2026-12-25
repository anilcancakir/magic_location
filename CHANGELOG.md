# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [1.1.0] - 2026-12-25

### Added

- `Whereabouts.status()` answers a `LocationStatus` (`precise`, `approximate`, `askable`, `refusedForGood`, `switchedOff` or `unsupported`): what a `read` would meet now, without a dialogue and without reading a position. A granted web permission is always `approximate`, and `askable` means that the next `read` may show the system's dialogue.
- `Whereabouts.read(purposeKey:)`: on a precise read, iOS asks a person who allowed only the approximate location for the precise one, for now, with the text that `NSLocationTemporaryUsageDescriptionDictionary` in `Info.plist` holds under that key. When the person declines, the read goes on with the approximate position; a key that is not listed throws a `StateError`.
- `LocationFound.isMocked` (a hint that software supplied the position, `null` on the web), `LocationFound.age` (how old the position was when the read answered) and `LocationFound.rounded(decimals)`, which rounds the coordinates.
- `FakeWhereabouts.currentStatus`, what `status` answers in a test, and `FakeWhereabouts.lastPurposeKey`.

### Changed

- Two `LocationFound` are equal only when `isMocked` is equal too. `age` does not count, so the same position read twice stays equal.

## [1.0.0] - 2026-12-25

### Added

- **Initial release, 1.0.0.** `Whereabouts.read` answers one reading, approximate by default, of where the person stands on Android, iOS 15.0 and later and the web: a `LocationFound` with latitude, longitude and accuracy, or a `LocationMissing` that says `refused`, `refusedForGood`, `switchedOff`, `unavailable` (another read may work) or `unsupported` (none will). It asks for the permission while the app is in use only, never in the background. Requires Dart 3.13 and Flutter 3.47.
- `Whereabouts.read(precise: true)` asks for a position within about 100 m. On Android the app declares `ACCESS_FINE_LOCATION` itself (without it, or with a `maxSdkVersion` that drops it, the read throws a `StateError` that says so), and a person who granted the approximate location earlier is offered the upgrade at most once per installation. A known position answers only when it is within 100 m, Android goes on to GPS past a coarser answer and falls back to the best position it has, the browser reads with high accuracy and no cache, and a person who grants the approximate location still gets a `LocationFound`.
- On iOS a permission dialog that the system drops without an answer, for example when the person leaves the app, ends the read as `unavailable` instead of waiting for ever.
- `timeout` (15 seconds) bounds the search for a position, not the permission dialog; `maxAge` (2 minutes) lets a recent position answer at once, and `Duration.zero` always starts a search, which Android itself may answer with a position up to 30 seconds old; overlapping calls share one reading (a precise call reads after a coarse one, and on the web a call later than `timeout` joins no read that is still open); a search ends when the app leaves the screen.
- `Whereabouts.openSettings`, which opens the app's page in the phone's settings.
- Native code of our own: `LocationManager` on Android (no Google Play services), `CLLocationManager.requestLocation` on iOS, `navigator.geolocation` on the web. Windows, macOS, Linux and tvOS answer `unsupported`, and so does a page that is not secure. Nothing is logged.
- `Whereabouts.fake`, whose `FakeWhereabouts` answers what a test says and records what the app asked for.
- The Android manifest entries (`ACCESS_COARSE_LOCATION`, the location features as optional), merged into the app by Gradle.
- `install.yaml` for `dart run magic:dowel plugin:install magic_location`, which lists the usage string the app has to add.
