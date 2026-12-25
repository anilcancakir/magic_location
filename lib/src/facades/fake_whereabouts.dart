import '../location_reading.dart';
import '../location_status.dart';
import '../platform/location_source.dart';

/// The device `Whereabouts.fake` installs: a test says what it answers and
/// asserts on what the app asked for.
final class FakeWhereabouts implements LocationSource {
  FakeWhereabouts(this.answer);

  /// What `Whereabouts.read` answers from now on.
  LocationReading answer;

  /// What `Whereabouts.status` answers from now on.
  LocationStatus currentStatus = LocationStatus.askable;

  /// What `Whereabouts.openSettings` answers from now on.
  bool opensSettings = true;

  int _readCount = 0;
  int _openSettingsCount = 0;
  bool _lastReadWasPrecise = false;
  String? _lastPurposeKey;

  /// How often the app called `Whereabouts.read`.
  int get readCount => _readCount;

  /// Whether the last `Whereabouts.read` asked for a precise position. False
  /// before the first one.
  bool get lastReadWasPrecise => _lastReadWasPrecise;

  /// The `purposeKey` the last `Whereabouts.read` passed. Null before the first
  /// one, and after a read without a key.
  String? get lastPurposeKey => _lastPurposeKey;

  /// How often the app called `Whereabouts.openSettings`.
  int get openSettingsCount => _openSettingsCount;

  @override
  Future<LocationReading> read({
    required Duration timeout,
    required Duration maxAge,
    required bool precise,
    required String? purposeKey,
  }) async {
    _readCount++;
    _lastReadWasPrecise = precise;
    _lastPurposeKey = purposeKey;

    return answer;
  }

  @override
  Future<LocationStatus> status() async => currentStatus;

  @override
  Future<bool> openSettings() async {
    _openSettingsCount++;

    return opensSettings;
  }

  /// Assert that the app called `Whereabouts.read`.
  void assertRead() {
    if (_readCount > 0) return;

    throw AssertionError(
      'Expected Whereabouts.read to have been called, but it was not.',
    );
  }

  /// Assert that the app never called `Whereabouts.read`.
  void assertNothingRead() {
    if (_readCount == 0) return;

    throw AssertionError(
      'Expected no Whereabouts.read, but it was called $_readCount time(s).',
    );
  }

  /// Assert that the last `Whereabouts.read` was `precise: true`.
  void assertPreciseRead() {
    if (_lastReadWasPrecise) return;

    throw AssertionError(
      _readCount == 0
          ? 'Expected a precise Whereabouts.read, but it was never called.'
          : 'Expected the last Whereabouts.read to be precise, but it was not.',
    );
  }

  /// Assert that the app called `Whereabouts.openSettings`.
  void assertSettingsOpened() {
    if (_openSettingsCount > 0) return;

    throw AssertionError(
      'Expected Whereabouts.openSettings to have been called, but it was not.',
    );
  }
}
