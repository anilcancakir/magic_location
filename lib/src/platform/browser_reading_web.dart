import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../location_reading.dart';
import 'browser_answer.dart';

/// Reads one position with `navigator.geolocation`, which prompts by itself.
///
/// The browser's [timeout] starts once the person has answered the prompt, so
/// no Dart timer runs over it. A browser cannot cancel a read: one left behind
/// by a hidden tab ends by that timeout.
Future<LocationReading> readFromBrowser({
  required Duration timeout,
  required Duration maxAge,
  required bool precise,
}) {
  // An insecure page has the API, but it fails there as if the person refused.
  final web.Navigator navigator = web.window.navigator;
  if (!web.window.isSecureContext || !navigator.has('geolocation')) {
    return Future<LocationReading>.value(LocationMissing.unsupported);
  }

  final Completer<LocationReading> reading = Completer<LocationReading>();

  navigator.geolocation.getCurrentPosition(
    ((web.GeolocationPosition position) {
      reading.complete(
        LocationFound(
          latitude: position.coords.latitude.toDouble(),
          longitude: position.coords.longitude.toDouble(),
          accuracyMeters: position.coords.accuracy.toDouble(),
        ),
      );
    }).toJS,
    ((web.GeolocationPositionError error) {
      reading.complete(_missing(error.code));
    }).toJS,
    web.PositionOptions(
      enableHighAccuracy: precise,
      timeout: timeout.inMilliseconds,
      maximumAge: maxAge.inMilliseconds,
    ),
  );

  return reading.future;
}

Future<LocationMissing> _missing(int code) async =>
    missingForBrowserError(code, await _permission());

/// Null in a browser without the Permissions API.
Future<String?> _permission() async {
  final web.Navigator navigator = web.window.navigator;
  if (!navigator.has('permissions')) return null;

  final web.PermissionStatus status = await navigator.permissions
      .query(<String, String>{'name': 'geolocation'}.jsify()! as JSObject)
      .toDart;

  return status.state;
}
