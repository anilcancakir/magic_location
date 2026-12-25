import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart' show MagicPlatform;

import '../location_reading.dart';
import 'browser_reading.dart';
import 'location_source.dart';

/// The device's own position, through the native half on `magic_location`, or
/// through the browser on the web.
///
/// The native half answers single questions; the order they are asked in, what
/// the answers mean, the timeout and the sharing of one reading live here.
class DeviceLocationSource implements LocationSource {
  DeviceLocationSource({
    @visibleForTesting this._isWeb = kIsWeb,
    @visibleForTesting this._browser = readFromBrowser,
  });

  static const MethodChannel _channel = MethodChannel('magic_location');

  final bool _isWeb;

  final Future<LocationReading> Function({
    required Duration timeout,
    required Duration maxAge,
  })
  _browser;

  /// The reading under way, which a second call joins.
  Future<LocationReading>? _reading;

  /// tvOS reports itself as iOS, and the package has no plugin there.
  bool get _isPhone =>
      !_isWeb &&
      !MagicPlatform.isTvOS &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Inactive is not away: a permission dialogue makes the app inactive.
  bool get _isAway => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden || AppLifecycleState.paused => true,
    _ => false,
  };

  @override
  Future<LocationReading> read({
    required Duration timeout,
    required Duration maxAge,
  }) => _reading ??= _read(timeout, maxAge).whenComplete(() => _reading = null);

  @override
  Future<bool> openSettings() async {
    if (!_isPhone) return false;

    return (await _channel.invokeMethod<bool>('openSettings'))!;
  }

  Future<LocationReading> _read(Duration timeout, Duration maxAge) async {
    if (_isWeb) return _browser(timeout: timeout, maxAge: maxAge);
    if (!_isPhone || _isAway) return LocationMissing.unavailable;

    // 1. Services first: with them off, asking for the permission would show
    //    the wrong dialogue, or none.
    final bool? isOn = await _channel.invokeMethod<bool>('isOn');
    if (isOn == null) return LocationMissing.unavailable;
    if (!isOn) return LocationMissing.switchedOff;

    // 2. The permission, however long the person takes over the dialogue.
    final LocationMissing? missing = await _authorize();
    if (missing != null) return missing;

    // 3. The position, against the timeout.
    return _locate(timeout, maxAge);
  }

  /// Null once the position may be read.
  Future<LocationMissing?> _authorize() async {
    try {
      final String? answer = await _channel.invokeMethod<String>('authorize');

      return switch (answer!) {
        'granted' => null,
        'restricted' => LocationMissing.unavailable,
        final String name => LocationMissing.values.byName(name),
      };
    } on PlatformException catch (error) {
      switch (error.code) {
        case 'usage_missing' || 'permission_not_declared':
          throw StateError('magic_location: ${error.message}');
        case 'no_activity' || 'interrupted':
          return LocationMissing.unavailable;
        default:
          rethrow;
      }
    }
  }

  /// A known position younger than [maxAge], or a new one unless [timeout]
  /// passes or the app leaves the screen first.
  Future<LocationReading> _locate(Duration timeout, Duration maxAge) async {
    final Completer<Map<String, Object?>?> left =
        Completer<Map<String, Object?>?>();
    final AppLifecycleListener lifecycle = AppLifecycleListener(
      onHide: () {
        if (!left.isCompleted) left.complete(null);
      },
    );

    try {
      final Map<String, Object?>? known = await _position('lastFix');
      if (known != null &&
          Duration(milliseconds: known['age']! as int) < maxAge) {
        return _found(known);
      }

      final Map<String, Object?>? position = await Future.any(
        <Future<Map<String, Object?>?>>[_position('fix'), left.future],
      ).timeout(timeout, onTimeout: () => null);
      if (position != null) return _found(position);

      // The phone may still be searching.
      await _channel.invokeMethod<void>('cancel');

      return LocationMissing.unavailable;
    } finally {
      lifecycle.dispose();
    }
  }

  Future<Map<String, Object?>?> _position(String method) =>
      _channel.invokeMapMethod<String, Object?>(method);

  LocationFound _found(Map<String, Object?> position) => LocationFound(
    latitude: position['latitude']! as double,
    longitude: position['longitude']! as double,
    accuracyMeters: position['accuracy']! as double,
  );
}
