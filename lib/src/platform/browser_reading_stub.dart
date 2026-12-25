import '../location_reading.dart';

/// Stands in where there is no browser; `DeviceLocationSource` only asks it on
/// the web.
Future<LocationReading> readFromBrowser({
  required Duration timeout,
  required Duration maxAge,
}) async => LocationMissing.unavailable;
