import '../location_reading.dart';
import '../location_status.dart';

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

/// What the Permissions API state [permission] means for the next read, null
/// where the browser has none. Every state but `granted` and `denied` leaves the
/// browser free to prompt.
LocationStatus statusForBrowserPermission(String? permission) =>
    switch (permission) {
      'granted' => LocationStatus.approximate,
      'denied' => LocationStatus.refusedForGood,
      _ => LocationStatus.askable,
    };

/// How old a browser position is at [now]. [timestamp] is milliseconds since the
/// Unix epoch; one ahead of the clock counts as new.
Duration ageOfBrowserPosition(int timestamp, DateTime now) {
  final int age = now.millisecondsSinceEpoch - timestamp;

  return Duration(milliseconds: age > 0 ? age : 0);
}
