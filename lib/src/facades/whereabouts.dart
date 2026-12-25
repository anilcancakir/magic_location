import '../location_reading.dart';
import '../location_status.dart';
import '../platform/device_location_source.dart';
import '../platform/location_source.dart';
import 'fake_whereabouts.dart';

/// Where the person stands: one reading, asked for by the person, approximate
/// unless the app asks for a precise one.
///
/// It is not called `Location` because `magic` exports `package:timezone`,
/// which already has a `Location`.
///
/// Call it from something the person did, such as a "near me" button: the
/// system asks for the permission there, while the app is in use only. Nothing
/// is tracked, nothing runs in the background and nothing is logged.
///
/// ```dart
/// switch (await Whereabouts.read()) {
///   case LocationFound(:final latitude, :final longitude):
///     showNearby(latitude, longitude);
///   case LocationMissing.refusedForGood:
///     await Whereabouts.openSettings();
///   case LocationMissing():
///     askForTheCity();
/// }
/// ```
abstract final class Whereabouts {
  static final LocationSource _device = DeviceLocationSource();

  static FakeWhereabouts? _fake;

  static LocationSource get _source => _fake ?? _device;

  /// Asks for the permission when it was never answered, then reads one
  /// position and stops.
  ///
  /// After a refusal that the system still lets the app ask again about
  /// (Android, a browser), the next call asks again.
  ///
  /// - [timeout] is how long reading the position may take. The time the
  ///   person takes over the permission dialogue does not count.
  /// - [maxAge] is how old a position the device already knows may be to
  ///   answer at once. [Duration.zero] always starts a search, which Android
  ///   itself may still answer with a position up to 30 seconds old.
  /// - [precise] asks for a position within about 100 m instead of an
  ///   approximate one. A person may still grant only the approximate location,
  ///   so read [LocationFound.accuracyMeters]. A known position answers at once
  ///   only when it is within 100 m. On Android the app declares
  ///   `ACCESS_FINE_LOCATION` itself; a person who granted the approximate
  ///   permission earlier is offered the upgrade at most once per installation.
  ///   With the precise permission, Android goes on to GPS past an answer
  ///   coarser than 100 m, and answers the best position it has when GPS finds
  ///   none or [timeout] passes.
  /// - [purposeKey] is for a precise read on iOS: the key under
  ///   `NSLocationTemporaryUsageDescriptionDictionary` in `Info.plist` whose
  ///   text the system shows when it asks a person who allowed only the
  ///   approximate location for the precise one, for now. Null never asks. When
  ///   the person declines, the read goes on with the approximate position.
  ///   Other platforms and coarse reads ignore it.
  ///
  /// Calls that overlap share one reading, with the arguments of the first,
  /// except that a precise call never takes the position of a coarse one: it
  /// reads after it, unless the coarse one ended refused, unsupported or with
  /// location services off. A read ends as [LocationMissing.unavailable] when
  /// the app leaves the screen while the position is searched. On the web a
  /// read stays open for as long as the browser leaves its prompt unanswered; a
  /// call later than [timeout] starts one of its own.
  ///
  /// Never throws for what a [LocationMissing] names. Throws a [StateError]
  /// for a setup mistake: an `Info.plist` without
  /// `NSLocationWhenInUseUsageDescription`, a [purposeKey] that `Info.plist`
  /// does not list under `NSLocationTemporaryUsageDescriptionDictionary`, an
  /// Android manifest without the location permission, or a precise read
  /// without `ACCESS_FINE_LOCATION` in it. A permission with a `maxSdkVersion`
  /// below the phone's Android version counts as not declared.
  static Future<LocationReading> read({
    Duration timeout = const Duration(seconds: 15),
    Duration maxAge = const Duration(minutes: 2),
    bool precise = false,
    String? purposeKey,
  }) => _source.read(
    timeout: timeout,
    maxAge: maxAge,
    precise: precise,
    purposeKey: purposeKey,
  );

  /// What a [read] would meet now, without a dialog and without reading a
  /// position. Location services that are off answer before the permission, as
  /// in [read]; a browser cannot say whether they are off.
  ///
  /// Never throws for a setup mistake: [read] does.
  static Future<LocationStatus> status() => _source.status();

  /// Opens the app's page in the phone's settings, where a refused permission
  /// is turned back on, and answers whether it opened. False on the web and on
  /// every platform but Android and iOS.
  static Future<bool> openSettings() => _source.openSettings();

  /// Replaces the device in a test with one that answers [answer], until
  /// [unfake]. Returns it, to change the answer and to assert on.
  static FakeWhereabouts fake(LocationReading answer) =>
      _fake = FakeWhereabouts(answer);

  /// Puts the device back after [fake].
  static void unfake() => _fake = null;
}
