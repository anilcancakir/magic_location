/// What `Whereabouts.read` answers: a [LocationFound], or the reason it is a
/// [LocationMissing].
///
/// ```dart
/// switch (await Whereabouts.read()) {
///   case LocationFound(:final latitude, :final longitude):
///     search(latitude, longitude);
///   case LocationMissing.refused:
///     explain();
///   case LocationMissing.refusedForGood:
///     offerSettings();
///   case LocationMissing.switchedOff:
///     askToTurnLocationOn();
///   case LocationMissing.unavailable:
///     offerAnotherTry();
///   case LocationMissing.unsupported:
///     askForTheCity();
/// }
/// ```
sealed class LocationReading {}

/// One position of the device.
///
/// It has no `toString` of its own on purpose: a position that lands in a log
/// line by accident shows nothing of where the person was.
final class LocationFound implements LocationReading {
  const LocationFound({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });

  /// Degrees, WGS 84.
  final double latitude;

  /// Degrees, WGS 84.
  final double longitude;

  /// The radius in meters the position is within, as the device reports it.
  /// An approximate permission gives kilometers, not meters, on a precise read
  /// too.
  final double accuracyMeters;

  @override
  bool operator ==(Object other) =>
      other is LocationFound &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.accuracyMeters == accuracyMeters;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyMeters);
}

/// Why there is no position.
enum LocationMissing implements LocationReading {
  /// The person said no, and the system asks again on the next
  /// `Whereabouts.read`.
  refused,

  /// The person said no and the system will not ask again: only the settings
  /// change that.
  refusedForGood,

  /// Location services are off for the whole device. No permission was asked.
  /// The page `Whereabouts.openSettings` opens has no switch for them.
  switchedOff,

  /// No position this time, which another `Whereabouts.read` may mend: no
  /// signal, no answer in time, the app not on screen, or a permission dialogue
  /// that went away without an answer.
  unavailable,

  /// No position here however often the app reads: a platform the package does
  /// not read on, a device without location hardware, a restriction on the
  /// device (iOS), a browser without geolocation or a page that is not secure.
  unsupported,
}
