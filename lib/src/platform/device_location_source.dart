import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart' show MagicPlatform;

import '../location_reading.dart';
import '../location_status.dart';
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
    @visibleForTesting this._browserStatus = browserStatus,
  });

  static const MethodChannel _channel = MethodChannel('magic_location');

  /// The widest radius a known position may have to answer a precise read. The
  /// Android half searches on past the same radius.
  static const double _preciseMeters = 100;

  final bool _isWeb;

  final Future<LocationReading> Function({
    required Duration timeout,
    required Duration maxAge,
    required bool precise,
  })
  _browser;

  final Future<LocationStatus> Function() _browserStatus;

  /// The reading under way, which a second call joins.
  Future<LocationReading>? _reading;

  /// Whether [_reading] is a precise one.
  bool _isPrecise = false;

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
    required bool precise,
    required String? purposeKey,
  }) {
    // 1. Join the reading under way, unless it is coarser than what is asked.
    final Future<LocationReading>? running = _reading;
    if (running != null && (_isPrecise || !precise)) return running;

    // 2. A precise read behind a coarse one waits for it, so that there is
    //    never more than one dialogue and one search.
    final Future<LocationReading> next = running == null
        ? _read(timeout, maxAge, precise, purposeKey)
        : running.then(
            (LocationReading coarse) => switch (coarse) {
              // The person just said no, or location is off or not there:
              // asking again in the same breath would only nag.
              LocationMissing.refused ||
              LocationMissing.refusedForGood ||
              LocationMissing.switchedOff ||
              LocationMissing.unsupported => coarse,
              _ => _read(timeout, maxAge, precise, purposeKey),
            },
          );
    _isPrecise = precise;

    late final Future<LocationReading> reading;
    void leave() {
      if (identical(_reading, reading)) _reading = null;
    }

    // 3. A browser may hide its prompt and never call back, and its own timeout
    //    only runs after the prompt. So that later calls do not wait for ever
    //    too, they stop joining after the timeout. While the prompt is still up
    //    that is harmless: the one answer ends both reads.
    final Timer? stale = _isWeb ? Timer(timeout, leave) : null;
    reading = next.whenComplete(() {
      stale?.cancel();
      leave();
    });

    return _reading = reading;
  }

  @override
  Future<LocationStatus> status() async {
    if (_isWeb) return _browserStatus();
    if (!_isPhone) return LocationStatus.unsupported;

    // 1. Services first, in the order of a read.
    final bool? isOn = await _channel.invokeMethod<bool>('isOn');
    if (isOn == null) return LocationStatus.unsupported;
    if (!isOn) return LocationStatus.switchedOff;

    // 2. The permission as it stands; `status` never shows a dialog.
    final String? answer = await _channel.invokeMethod<String>('status');

    return switch (answer!) {
      'restricted' => LocationStatus.unsupported,
      final String name => LocationStatus.values.byName(name),
    };
  }

  @override
  Future<bool> openSettings() async {
    if (!_isPhone) return false;

    return (await _channel.invokeMethod<bool>('openSettings'))!;
  }

  Future<LocationReading> _read(
    Duration timeout,
    Duration maxAge,
    bool precise,
    String? purposeKey,
  ) async {
    if (_isWeb) {
      // The browser cannot say how accurate its cache is before it answers, so
      // a precise read takes none of it.
      return _browser(
        timeout: timeout,
        maxAge: precise ? Duration.zero : maxAge,
        precise: precise,
      );
    }
    if (!_isPhone) return LocationMissing.unsupported;
    if (_isAway) return LocationMissing.unavailable;

    // 1. Services first: with them off, asking for the permission would show
    //    the wrong dialogue, or none.
    final bool? isOn = await _channel.invokeMethod<bool>('isOn');
    if (isOn == null) return LocationMissing.unsupported;
    if (!isOn) return LocationMissing.switchedOff;

    // 2. The permission, however long the person takes over the dialogue.
    final LocationMissing? missing = await _authorize(
      precise,
      precise ? purposeKey : null,
    );
    if (missing != null) return missing;

    // 3. The position, against the timeout.
    return _locate(timeout, maxAge, precise);
  }

  /// Null once the position may be read.
  Future<LocationMissing?> _authorize(bool precise, String? purposeKey) async {
    try {
      final String? answer = await _channel.invokeMethod<String>(
        'authorize',
        // A key left out reads as null on the native side.
        <String, Object>{'precise': precise, 'purposeKey': ?purposeKey},
      );

      return switch (answer!) {
        'granted' => null,
        'restricted' => LocationMissing.unsupported,
        final String name => LocationMissing.values.byName(name),
      };
    } on PlatformException catch (error) {
      switch (error.code) {
        case 'usage_missing' || 'permission_not_declared' || 'purpose_missing':
          throw StateError('magic_location: ${error.message}');
        case 'no_activity' || 'interrupted':
          return LocationMissing.unavailable;
        default:
          rethrow;
      }
    }
  }

  /// A known position younger than [maxAge] (and, when [precise], within
  /// [_preciseMeters]), or a new one unless [timeout] passes or the app leaves
  /// the screen first.
  Future<LocationReading> _locate(
    Duration timeout,
    Duration maxAge,
    bool precise,
  ) async {
    final Completer<Map<String, Object?>?> left =
        Completer<Map<String, Object?>?>();
    final AppLifecycleListener lifecycle = AppLifecycleListener(
      onHide: () {
        if (!left.isCompleted) left.complete(null);
      },
    );

    try {
      final Map<String, Object?>? known = await _position('lastFix', precise);
      if (known != null &&
          Duration(milliseconds: known['age']! as int) < maxAge &&
          (!precise || (known['accuracy']! as double) <= _preciseMeters)) {
        return _found(known);
      }

      final Future<Map<String, Object?>?> fix = _position('fix', precise);
      final Map<String, Object?>? position = await Future.any(
        <Future<Map<String, Object?>?>>[fix, left.future],
      ).timeout(timeout, onTimeout: () => null);
      if (position != null) return _found(position);

      // The phone may still be searching. Out of time, it answers `fix` with
      // the position it held back as too coarse, if any; an app that left the
      // screen gets none.
      await _channel.invokeMethod<void>('cancel');
      final Map<String, Object?>? held = left.isCompleted ? null : await fix;

      return held == null ? LocationMissing.unavailable : _found(held);
    } finally {
      lifecycle.dispose();
    }
  }

  Future<Map<String, Object?>?> _position(String method, bool precise) =>
      _channel.invokeMapMethod<String, Object?>(method, <String, Object>{
        'precise': precise,
      });

  LocationFound _found(Map<String, Object?> position) => LocationFound(
    latitude: position['latitude']! as double,
    longitude: position['longitude']! as double,
    accuracyMeters: position['accuracy']! as double,
    isMocked: position['mocked'] as bool?,
    age: Duration(milliseconds: position['age']! as int),
  );
}
