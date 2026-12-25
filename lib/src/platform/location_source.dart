import '../location_reading.dart';

/// Where `Whereabouts` gets its answers: the device, or the fake of a test.
abstract interface class LocationSource {
  Future<LocationReading> read({
    required Duration timeout,
    required Duration maxAge,
    required bool precise,
  });

  Future<bool> openSettings();
}
