import '../location_reading.dart';
import '../location_status.dart';

/// Stands in where there is no browser; `DeviceLocationSource` only asks it on
/// the web.
Future<LocationReading> readFromBrowser({
  required Duration timeout,
  required Duration maxAge,
  required bool precise,
}) async => LocationMissing.unsupported;

/// Stands in where there is no browser, as [readFromBrowser] does.
Future<LocationStatus> browserStatus() async => LocationStatus.unsupported;
