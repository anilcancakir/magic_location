# Magic Location Plugin

One reading of where the person stands for Flutter on Android, iOS and the web (`Whereabouts.read`, approximate unless `precise: true`), with the permission handled, over the package's own native code, with `FakeWhereabouts` for tests. It depends on `magic` for `MagicPlatform.isTvOS` only (no provider, no Magic boot) and on no other location package.

**Version:** 1.1.0 · **Dart:** >=3.13.0 · **Flutter:** >=3.47.0 · The invariant every change keeps: one reading the person asked for, in use only, approximate unless the app asks for a precise one, and never logged.

## Commands

| Command | Description |
|---------|-------------|
| `flutter test --coverage`, `flutter analyze --no-fatal-infos`, `dart format .`, `flutter pub publish --dry-run` | Tests, static analysis, format, pre-publish check |
| `python3 tool/check-docs.py` | Docs gate; run it after any `doc/` change |
| `cd <app>/android && ./gradlew :magic_location:testDebugUnitTest` | Android unit tests, from an app that uses the package |

The native halves have no other test: after a change under `android/` or `ios/`, build an app that depends on the package by path (`flutter build apk --debug`, `flutter build ios --no-codesign --debug`). The web file never runs on the VM: build the same app for `web` after a change to it.

## Architecture

```
lib/
├── magic_location.dart              # Barrel export, the only public runtime API
├── cli.dart                         # Flutter-free barrel: the dowel provider only
└── src/
    ├── location_reading.dart        # LocationReading: LocationFound | LocationMissing
    ├── location_status.dart         # LocationStatus: what `Whereabouts.status` answers
    ├── facades/                     # whereabouts.dart (static facade, owns the contract), fake_whereabouts.dart
    ├── platform/                    # location_source.dart (interface), device_location_source.dart (rules, channel),
    │                                # browser_reading*.dart (conditional export), browser_answer.dart (web errors, status, age)
    └── cli/                         # MagicLocationDowelProvider; imports `dart:` and the dowel barrel only
android/                             # Kotlin: MagicLocationPlugin, LocationPermission, CurrentLocation; the rules with JVM tests in src/test/: PermissionRequest, PermissionAnswer, PermissionStatus, PositionSearch, KnownPosition (over Position)
ios/                                 # Swift: MagicLocationPlugin (podspec and Package.swift)
install.yaml                         # Post-install message only
example/                             # A status line and two read buttons; `flutter create` adds the platform folders
doc/                                 # User docs, published by the docs site: getting-started/, basics/, guides/
skills/magic-location/               # Agent skill, installed with `npx skills add anilcancakir/magic_location`
```

## Native Contract

One `MethodChannel`, `magic_location`. The native halves answer single questions; the order, the timeout, the sharing of one reading and what an answer means are Dart's.

| Method | Answer |
|--------|--------|
| `isOn` | `bool`, or null on a device without a location service (`unsupported` in Dart) |
| `authorize` `{precise, purposeKey}` | `granted` (approximate at least), `refused`, `refusedForGood` or `restricted` (`unsupported` in Dart). Shows the dialogue when the system still asks and answers after it; on Android a precise one asks fine and coarse together and offers an approximate grant the upgrade once per installation. `purposeKey` (a `String` on a precise read, else absent) is iOS only: a reduced-accuracy grant then asks for temporary full accuracy, and those waiters are a separate list that only its completion handler answers, `granted` also when declined. Errors: `usage_missing`, `permission_not_declared`, `purpose_missing` (a `StateError` in Dart), `no_activity`, `interrupted` (`unavailable`; on iOS also a dialogue dropped without a callback) |
| `status` | `precise`, `approximate`, `askable`, `refusedForGood` or `restricted` (`unsupported` in Dart), without a dialogue or a search. Dart asks `isOn` first |
| `lastFix` `{precise}` | `{latitude, longitude, accuracy, age, mocked}` (degrees, metres, milliseconds, `bool`; iOS leaves `mocked` out where it does not know) of a position the device already knows, or null. Android takes the youngest, for a precise read the youngest within 100 m; iOS knows only one and ignores `precise`, so Dart checks the radius too |
| `fix` `{precise}` | the same map for a new position, or null when none is found; iOS searches to 100 m either way. Android with `precise` and the fine permission holds an answer past 100 m back, asks GPS and answers the more accurate one |
| `cancel` | null; the waiting `fix` answers the position it held back, or null. Dart uses it after a timeout, not when the app left the screen |
| `openSettings` | `bool` |

A native half never logs, never searches without a `fix` and leaves no search running after `cancel` or a detach.

## Post-Change Checklist

Sync **before committing**; a change is not done while one of these is stale:

1. **`CHANGELOG.md`**: Add entry under `[Unreleased]` section
2. **`README.md`, `llms.txt` and the `doc/` pages**: Update if features, API, or usage changes
3. **`skills/magic-location/SKILL.md`**: Update when the API, a rule or a gotcha changes; its `version:` moves with the release
4. **`CLAUDE.md`**: Update the architecture tree when files move
5. **`example/`**: Keep `lib/main.dart` calling the real API

## Development Flow (TDD)

Red, green, refactor: write a failing test, the minimum code to pass it, then clean up with the tests green. The tests, `flutter analyze` and `dart format .` stay clean after every change.

## Testing

- `test/support/fake_location_platform.dart` stands in for both native halves: it holds an answer back with `gates`, keeps `fix` waiting with `slow`, and fails with `broken`
- A test of the web passes `DeviceLocationSource(isWeb: true, browser: ..., browserStatus: ...)`; one of tvOS sets `MagicPlatform.debugTvOSOverride` and resets it
- A timeout or a lifecycle change runs in `testWidgets` with `pump`; return the app to `resumed` before the test ends

## Key Gotchas

| Mistake | Fix |
|---------|-----|
| Naming anything `Location` | `magic` exports `package:timezone`, which has one |
| Answering `unavailable` for what no retry mends | That is `unsupported`; `unavailable` promises that another read may work |
| Reading `defaultTargetPlatform` alone to know the device | flutter-tvos reports an Apple TV as iOS, where the native half does not exist. Ask `MagicPlatform.isTvOS` first |
| Cancelling a read when the app turns `inactive` | The permission dialogue makes it inactive; only `hidden` and `paused` count |
| Running the timeout over `authorize` | The person takes as long as they take over the dialogue |
| Asking for `ACCESS_FINE_LOCATION` on a default read, or declaring it in the package's manifest | Coarse only unless `precise`; the app declares fine itself |
| Asking for the upgrade on every precise read | On Android once per installation: `PermissionRequest` and the stamp in the preferences. iOS asks on each read with a `purposeKey` |
| Waiting for a delegate callback after the iOS dialogue | iOS may drop it; check the status a delay after `didBecomeActive`, while still `active` |
| Settling the iOS upgrade waiters from the permission delegate | It also reports as the manager is made and as the accuracy changes, while that dialogue is up; only the completion handler answers `upgrading` |
| Letting a precise read join a coarse one | It waits and reads after it |
| Letting every call join an open web read | A browser may hide its prompt and never call back: calls stop joining after `timeout` |
| Taking a false `shouldShowRequestPermissionRationale` for "refused for good" | It is false when never asked and after a dialogue closed without an answer too; `PermissionAnswer` needs the rationale to have been due once, stamped with the installation's time |
| Writing the rationale stamp from `status` | A grant in the settings that the system resets later would read as a last refusal; `status` reads the stamp and clears it on a grant |
| Cancelling a `CancellationSignal` and waiting for the callback | None comes: `CurrentLocation.cancel` answers the search itself |
| Answering a `fix` outside `PositionSearch` | A second answer on a channel crashes the app, also after a platform call that threw; `PositionSearch` answers exactly once |
| Asking `GPS_PROVIDER` with a coarse permission below Android 12 | A `SecurityException`; add it only on 31 and later, or with fine |
| Asking iOS without `NSLocationWhenInUseUsageDescription` | No dialogue and no answer ever; the plugin fails with `usage_missing` first |
| Relative paths in `pubspec_overrides.yaml` | Use absolute ones; the file is never committed |

## Release

1. Open a `release:` PR that bumps `pubspec.yaml`, `ios/magic_location.podspec`, `android/build.gradle.kts`, `skills/magic-location/SKILL.md`, the version placeholder in `.github/ISSUE_TEMPLATE/bug_report.yml` and the `Version:` line above, and promotes `[Unreleased]` in `CHANGELOG.md`.
2. After it merges, tag the merge commit with the bare version (no `v`). `publish.yml` runs from the tag; the pub.dev Admin tab holds repository `anilcancakir/magic_location`, tag pattern `{{version}}` and push events only.
3. A failed `validate` is fixed forward: delete the tag, fix it on a PR and tag the new merge commit. If only `github-release` fails after pub.dev accepted the version, "Re-run failed jobs", or `gh release create <tag> --title <tag> --latest --verify-tag --notes-file <file>`.
4. The first publish (1.0.0) is a manual `flutter pub publish`, since tag-triggered OIDC cannot create a package.

## CI

- `ci.yml`: analyze, format and tests; `Build android`, `Build ios` and `Build web` build a `flutter create` app with `example/lib/main.dart` against the package by path, Android before its unit tests, iOS through both `Package.swift` and the podspec
- `changelog.yml`: a PR that changes `lib/`, `android/`, `ios/` or `install.yaml` must change `CHANGELOG.md` (Dependabot, `release:` and `skip-changelog` are exempt)
- `docs-link-check.yml`: `tool/check-docs.py` and lychee. `publish.yml`: version stamps, checks, pana 160/160, OIDC publish, GitHub Release, registry sync
