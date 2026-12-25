# magic_location example

The first line shows `Whereabouts.status`. `Where am I?` runs `Whereabouts.read`, `Where am I, precisely?` runs `Whereabouts.read(precise: true, purposeKey: 'exactSpot')`; both show the position, marked when the device says it is mocked, or why there is none. After a refusal that only the settings can change, a third button runs `Whereabouts.openSettings`.

```bash
cd example
flutter create --platforms=android,ios,web .
flutter run
```

`flutter create` adds the platform folders once; it leaves `lib/` and `pubspec.yaml` as they are. Before the first run on iOS, add both entries to `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Your location shows where you are.</string>
<key>NSLocationTemporaryUsageDescriptionDictionary</key>
<dict>
  <key>exactSpot</key>
  <string>The exact spot puts you on the right street.</string>
</dict>
```

A read fails with a `StateError` that names the missing one: the first is needed by both buttons, the second by the precise one. Android needs nothing for the first button; for the second, add `<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>` to `android/app/src/main/AndroidManifest.xml`.
