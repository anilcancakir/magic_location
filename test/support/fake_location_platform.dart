import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The native half on the `magic_location` channel: answers the calls the way
/// the Kotlin and Swift code does.
class FakeLocationPlatform {
  FakeLocationPlatform(this._messenger) {
    _messenger.setMockMethodCallHandler(_channel, _answer);
  }

  static const MethodChannel _channel = MethodChannel('magic_location');

  final TestDefaultBinaryMessenger _messenger;

  /// Every call that reached the platform, in order.
  final List<String> calls = <String>[];

  /// What the last call of each method carried.
  final Map<String, Object?> arguments = <String, Object?>{};

  bool? isOn = true;
  String authorization = 'granted';

  /// What `status` answers.
  String status = 'askable';

  /// What `lastFix` answers, null for no known position.
  Map<String, Object>? lastFix;

  /// What `fix` answers, null for no position.
  Map<String, Object>? fix = position(latitude: 41, longitude: 29);

  /// The position too coarse for a precise read that a slow `fix` holds back,
  /// which `cancel` then answers it with.
  Map<String, Object>? held;

  bool settingsOpen = true;

  /// The method that fails with a platform error, null for none.
  String? broken;
  String errorCode = 'error';

  /// Holds the answer to a method until its completer completes.
  final Map<String, Completer<void>> gates = <String, Completer<void>>{};

  /// Keeps `fix` waiting, as a phone without a signal does, until [answerFix]
  /// or `cancel`.
  bool slow = false;

  Completer<Map<String, Object>?>? _pending;

  /// Whether a `fix` waits and no `cancel` or answer ended it.
  bool get isFixing => _pending != null;

  /// How often [method] reached the platform.
  int count(String method) =>
      calls.where((String call) => call == method).length;

  static Map<String, Object> position({
    required double latitude,
    required double longitude,
    double accuracy = 100,
    int age = 0,
    bool? mocked,
  }) => <String, Object>{
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
    'age': age,
    'mocked': ?mocked,
  };

  /// Ends a slow `fix` with [answer].
  void answerFix(Map<String, Object>? answer) {
    _pending?.complete(answer);
    _pending = null;
  }

  void dispose() => _messenger.setMockMethodCallHandler(_channel, null);

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call.method);
    arguments[call.method] = call.arguments;
    await gates[call.method]?.future;
    if (broken == call.method) {
      throw PlatformException(code: errorCode, message: 'broken');
    }

    switch (call.method) {
      case 'isOn':
        return isOn;
      case 'authorize':
        return authorization;
      case 'status':
        return status;
      case 'lastFix':
        return lastFix;
      case 'fix':
        if (!slow) return fix;
        return (_pending = Completer<Map<String, Object>?>()).future;
      case 'cancel':
        answerFix(held);
        return null;
      case 'openSettings':
        return settingsOpen;
    }
    throw MissingPluginException();
  }
}
