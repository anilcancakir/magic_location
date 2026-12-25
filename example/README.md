# magic_location example

`Where am I?` runs `Whereabouts.read`, `Where am I, precisely?` runs `Whereabouts.read(precise: true)`; both show the position or why there is none. After a refusal that only the settings can change, a second button runs `Whereabouts.openSettings`.

```bash
cd example
flutter create --platforms=android,ios,web .
flutter run
```

`flutter create` adds the platform folders once; it leaves `lib/` and `pubspec.yaml` as they are. Before the first run on iOS, add `NSLocationWhenInUseUsageDescription` to `ios/Runner/Info.plist`, or the read fails with a `StateError` that says so. Android needs nothing for the first button; for the second, add `<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>` to `android/app/src/main/AndroidManifest.xml`.
