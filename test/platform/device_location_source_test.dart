import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_location/magic_location.dart';
import 'package:magic_location/src/platform/device_location_source.dart';

import '../support/fake_location_platform.dart';

void main() {
  late FakeLocationPlatform phone;
  late DeviceLocationSource source;

  setUp(() {
    final TestWidgetsFlutterBinding binding =
        TestWidgetsFlutterBinding.ensureInitialized();
    phone = FakeLocationPlatform(binding.defaultBinaryMessenger);
    source = DeviceLocationSource();
  });

  tearDown(() {
    phone.dispose();
    debugDefaultTargetPlatformOverride = null;
    MagicPlatform.debugTvOSOverride = null;
  });

  Future<LocationReading> read({
    Duration timeout = const Duration(seconds: 15),
    Duration maxAge = const Duration(minutes: 2),
  }) => source.read(timeout: timeout, maxAge: maxAge);

  group('each answer', () {
    test('a granted permission reads one position', () async {
      phone.fix = FakeLocationPlatform.position(
        latitude: 41.5,
        longitude: 29.5,
        accuracy: 80,
      );

      expect(
        await read(),
        const LocationFound(
          latitude: 41.5,
          longitude: 29.5,
          accuracyMeters: 80,
        ),
      );
      expect(phone.calls, <String>['isOn', 'authorize', 'lastFix', 'fix']);
    });

    test('services that are off answer before asking anything', () async {
      phone.isOn = false;

      expect(await read(), LocationMissing.switchedOff);
      expect(phone.calls, <String>['isOn']);
    });

    test('a device without a location service is unavailable', () async {
      phone.isOn = null;

      expect(await read(), LocationMissing.unavailable);
      expect(phone.calls, <String>['isOn']);
    });

    for (final (String answer, LocationMissing missing)
        in <(String, LocationMissing)>[
          ('refused', LocationMissing.refused),
          ('refusedForGood', LocationMissing.refusedForGood),
          ('restricted', LocationMissing.unavailable),
        ]) {
      test('$answer reads nothing and answers $missing', () async {
        phone.authorization = answer;

        expect(await read(), missing);
        expect(phone.count('fix'), 0);
      });
    }

    test('no position is unavailable', () async {
      phone.fix = null;

      expect(await read(), LocationMissing.unavailable);
    });

    for (final String code in <String>['no_activity', 'interrupted']) {
      test('$code is unavailable', () async {
        phone
          ..broken = 'authorize'
          ..errorCode = code;

        expect(await read(), LocationMissing.unavailable);
      });
    }

    for (final String code in <String>[
      'usage_missing',
      'permission_not_declared',
    ]) {
      test('$code is a programmer mistake, not an answer', () async {
        phone
          ..broken = 'authorize'
          ..errorCode = code;

        await expectLater(read(), throwsStateError);
      });
    }

    test('an error nobody knows reaches the caller', () async {
      phone.broken = 'fix';

      await expectLater(read(), throwsA(isA<PlatformException>()));
    });

    test(
      'tvOS, which reports itself as iOS, never opens the channel',
      () async {
        MagicPlatform.debugTvOSOverride = true;
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

        expect(await read(), LocationMissing.unavailable);
        expect(await source.openSettings(), isFalse);
        expect(phone.calls, isEmpty);
      },
    );

    test('a desktop never opens the channel', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;

      expect(await read(), LocationMissing.unavailable);
      expect(await source.openSettings(), isFalse);
      expect(phone.calls, isEmpty);
    });
  });

  group('a recent position', () {
    setUp(() {
      phone.lastFix = FakeLocationPlatform.position(
        latitude: 1,
        longitude: 2,
        age: 1000,
      );
    });

    test('younger than maxAge answers at once', () async {
      expect(
        await read(),
        const LocationFound(latitude: 1, longitude: 2, accuracyMeters: 100),
      );
      expect(phone.count('fix'), 0);
    });

    test('as old as maxAge is read anew', () async {
      final LocationReading reading = await read(
        maxAge: const Duration(seconds: 1),
      );

      expect((reading as LocationFound).latitude, 41);
      expect(phone.count('fix'), 1);
    });
  });

  group('overlapping calls', () {
    test('share one reading', () async {
      phone.gates['authorize'] = Completer<void>();

      final Future<LocationReading> first = read();
      final Future<LocationReading> second = read();
      await pumpEventQueue();
      phone.gates['authorize']!.complete();

      expect(await first, await second);
      expect(phone.count('authorize'), 1);
      expect(phone.count('fix'), 1);
    });

    test('a call after the answer reads again', () async {
      await read();
      await read();

      expect(phone.count('authorize'), 2);
    });

    test('share a programmer mistake and leave nothing behind', () async {
      phone
        ..broken = 'authorize'
        ..errorCode = 'usage_missing';

      final Future<LocationReading> first = read();
      final Future<LocationReading> second = read();
      await Future.wait(<Future<void>>[
        expectLater(first, throwsStateError),
        expectLater(second, throwsStateError),
      ]);

      phone.broken = null;
      expect(await read(), isA<LocationFound>());
    });
  });

  group('the timeout', () {
    testWidgets('answers unavailable and cancels the read', (tester) async {
      phone.slow = true;
      LocationReading? reading;

      unawaited(
        read(timeout: const Duration(seconds: 5)).then((r) => reading = r),
      );
      await tester.pump(const Duration(seconds: 4));
      expect(reading, isNull);
      expect(phone.isFixing, isTrue);

      await tester.pump(const Duration(seconds: 2));

      expect(reading, LocationMissing.unavailable);
      expect(phone.count('cancel'), 1);
      expect(phone.isFixing, isFalse);
    });

    testWidgets('does not run while the permission is asked', (tester) async {
      phone.gates['authorize'] = Completer<void>();
      LocationReading? reading;

      unawaited(
        read(timeout: const Duration(seconds: 1)).then((r) => reading = r),
      );
      await tester.pump(const Duration(minutes: 1));
      expect(reading, isNull);

      phone.gates['authorize']!.complete();
      await tester.pump();

      expect(reading, isA<LocationFound>());
    });
  });

  group('the app leaving the front', () {
    Future<void> move(WidgetTester tester, AppLifecycleState state) async {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }

    Future<void> comeBack(WidgetTester tester) async {
      await move(tester, AppLifecycleState.hidden);
      await move(tester, AppLifecycleState.inactive);
      await move(tester, AppLifecycleState.resumed);
    }

    testWidgets('cancels a running read', (tester) async {
      await move(tester, AppLifecycleState.resumed);
      phone.slow = true;
      LocationReading? reading;

      unawaited(read().then((r) => reading = r));
      await tester.pump();
      await move(tester, AppLifecycleState.inactive);
      expect(reading, isNull);
      await move(tester, AppLifecycleState.hidden);

      expect(reading, LocationMissing.unavailable);
      expect(phone.isFixing, isFalse);
      await move(tester, AppLifecycleState.inactive);
      await move(tester, AppLifecycleState.resumed);
    });

    testWidgets('leaves the dialogue alone, which only takes the focus', (
      tester,
    ) async {
      await move(tester, AppLifecycleState.resumed);
      phone.gates['authorize'] = Completer<void>();
      LocationReading? reading;

      unawaited(read().then((r) => reading = r));
      await tester.pump();
      await move(tester, AppLifecycleState.inactive);
      phone.gates['authorize']!.complete();
      await tester.pump();

      expect(reading, isA<LocationFound>());
      await move(tester, AppLifecycleState.resumed);
    });

    testWidgets('starts no read while the app is away', (tester) async {
      await move(tester, AppLifecycleState.resumed);
      await move(tester, AppLifecycleState.inactive);
      await move(tester, AppLifecycleState.hidden);
      await move(tester, AppLifecycleState.paused);

      expect(await read(), LocationMissing.unavailable);
      expect(phone.calls, isEmpty);
      await comeBack(tester);
    });
  });

  group('the settings', () {
    test('answer whether they opened', () async {
      expect(await source.openSettings(), isTrue);
      phone.settingsOpen = false;
      expect(await source.openSettings(), isFalse);
      expect(phone.calls, <String>['openSettings', 'openSettings']);
    });
  });

  group('the browser', () {
    test('reads through the browser, shared and without the channel', () async {
      final List<(Duration, Duration)> asked = <(Duration, Duration)>[];
      final Completer<LocationReading> browser = Completer<LocationReading>();
      source = DeviceLocationSource(
        isWeb: true,
        browser: ({required timeout, required maxAge}) {
          asked.add((timeout, maxAge));
          return browser.future;
        },
      );

      final Future<LocationReading> first = read();
      final Future<LocationReading> second = read();
      browser.complete(LocationMissing.refused);

      expect(await first, LocationMissing.refused);
      expect(await second, LocationMissing.refused);
      expect(asked, <(Duration, Duration)>[
        (const Duration(seconds: 15), const Duration(minutes: 2)),
      ]);
      expect(await source.openSettings(), isFalse);
      expect(phone.calls, isEmpty);
    });
  });
}
