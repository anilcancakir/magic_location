import '../location_reading.dart';

/// What a `GeolocationPositionError` of the browser means.
///
/// [code] is 1 when the permission was denied, 2 without a position and 3 when
/// it took too long. [permission] is what the Permissions API says afterwards,
/// null where the browser has none: only `denied` means the browser will not
/// prompt again, while a prompt the person closed leaves it at `prompt`.
LocationMissing missingForBrowserError(int code, String? permission) {
  if (code != 1) return LocationMissing.unavailable;

  return permission == 'denied'
      ? LocationMissing.refusedForGood
      : LocationMissing.refused;
}
