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
    bool precise = false,
    String? purposeKey,
  }) => source.read(
    timeout: timeout,
    maxAge: maxAge,
    precise: precise,
    purposeKey: purposeKey,
  );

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

    test('a device without a location service is unsupported', () async {
      phone.isOn = null;

      expect(await read(), LocationMissing.unsupported);
      expect(phone.calls, <String>['isOn']);
    });

    for (final (String answer, LocationMissing missing)
        in <(String, LocationMissing)>[
          ('refused', LocationMissing.refused),
          ('refusedForGood', LocationMissing.refusedForGood),
          ('restricted', LocationMissing.unsupported),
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
      'purpose_missing',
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

        expect(await read(), LocationMissing.unsupported);
        expect(await source.openSettings(), isFalse);
        expect(phone.calls, isEmpty);
      },
    );

    test('a desktop never opens the channel', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;

      expect(await read(), LocationMissing.unsupported);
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

  group('what a position says about itself', () {
    for (final (String said, bool? mocked) in <(String, bool?)>[
      ('a mocked position', true),
      ('a position of the device', false),
      ('a platform that cannot say', null),
    ]) {
      test('$said is $mocked', () async {
        phone.fix = FakeLocationPlatform.position(
          latitude: 41,
          longitude: 29,
          mocked: mocked,
        );

        final LocationReading reading = await read();

        expect((reading as LocationFound).isMocked, mocked);
      });
    }

    test('a new position carries its age', () async {
      phone.fix = FakeLocationPlatform.position(
        latitude: 41,
        longitude: 29,
        age: 250,
      );

      final LocationReading reading = await read();

      expect((reading as LocationFound).age, const Duration(milliseconds: 250));
    });

    test('a known position carries its age and mock flag', () async {
      phone.lastFix = FakeLocationPlatform.position(
        latitude: 1,
        longitude: 2,
        age: 1000,
        mocked: true,
      );

      final LocationReading reading = await read();

      expect(
        reading,
        const LocationFound(
          latitude: 1,
          longitude: 2,
          accuracyMeters: 100,
          isMocked: true,
        ),
      );
      expect((reading as LocationFound).age, const Duration(seconds: 1));
    });
  });

  group('the status', () {
    for (final (String answer, LocationStatus status)
        in <(String, LocationStatus)>[
          ('precise', LocationStatus.precise),
          ('approximate', LocationStatus.approximate),
          ('askable', LocationStatus.askable),
          ('refusedForGood', LocationStatus.refusedForGood),
          ('restricted', LocationStatus.unsupported),
        ]) {
      test('$answer is $status, without a dialog or a position', () async {
        phone.status = answer;

        expect(await source.status(), status);
        expect(phone.calls, <String>['isOn', 'status']);
        expect(phone.arguments['status'], isNull);
      });
    }

    test('services that are off answer before the permission', () async {
      phone.isOn = false;

      expect(await source.status(), LocationStatus.switchedOff);
      expect(phone.calls, <String>['isOn']);
    });

    test('a device without a location service is unsupported', () async {
      phone.isOn = null;

      expect(await source.status(), LocationStatus.unsupported);
      expect(phone.calls, <String>['isOn']);
    });

    test('tvOS never opens the channel', () async {
      MagicPlatform.debugTvOSOverride = true;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      expect(await source.status(), LocationStatus.unsupported);
      expect(phone.calls, isEmpty);
    });

    test('a desktop never opens the channel', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;

      expect(await source.status(), LocationStatus.unsupported);
      expect(phone.calls, isEmpty);
    });

    test('the web asks the browser, not the channel', () async {
      source = DeviceLocationSource(
        isWeb: true,
        browserStatus: () async => LocationStatus.approximate,
      );

      expect(await source.status(), LocationStatus.approximate);
      expect(phone.calls, isEmpty);
    });
  });

  group('a purpose key', () {
    const Map<String, Object> asked = <String, Object>{
      'precise': true,
      'purposeKey': 'near',
    };

    test('travels to authorize on a precise read, and no further', () async {
      await read(precise: true, purposeKey: 'near');

      expect(phone.arguments['authorize'], asked);
      expect(phone.arguments['lastFix'], <String, Object>{'precise': true});
      expect(phone.arguments['fix'], <String, Object>{'precise': true});
    });

    test('is not sent on a coarse read', () async {
      await read(purposeKey: 'near');

      expect(phone.arguments['authorize'], <String, Object>{'precise': false});
    });

    test('of the first precise read holds for one that joins it', () async {
      phone.gates['authorize'] = Completer<void>();

      final Future<LocationReading> first = read(
        precise: true,
        purposeKey: 'near',
      );
      final Future<LocationReading> second = read(
        precise: true,
        purposeKey: 'other',
      );
      await pumpEventQueue();
      phone.gates['authorize']!.complete();

      expect(await first, await second);
      expect(phone.count('authorize'), 1);
      expect(phone.arguments['authorize'], asked);
    });

    test('of a precise read waiting behind a coarse one is kept', () async {
      phone.gates['authorize'] = Completer<void>();

      final Future<LocationReading> coarse = read();
      final Future<LocationReading> precise = read(
        precise: true,
        purposeKey: 'near',
      );
      await pumpEventQueue();
      phone.gates['authorize']!.complete();
      await Future.wait(<Future<LocationReading>>[coarse, precise]);

      expect(phone.count('authorize'), 2);
      expect(phone.arguments['authorize'], asked);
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

    test('an interrupted dialogue leaves the next read to ask again', () async {
      phone
        ..broken = 'authorize'
        ..errorCode = 'interrupted';

      final Future<LocationReading> first = read();
      final Future<LocationReading> second = read();
      expect(await first, LocationMissing.unavailable);
      expect(await second, LocationMissing.unavailable);
      expect(phone.count('fix'), 0);

      phone.broken = null;
      expect(await read(), isA<LocationFound>());
      expect(phone.count('authorize'), 2);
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

  group('a precise read', () {
    const Map<String, Object> precisely = <String, Object>{'precise': true};
    const Map<String, Object> coarsely = <String, Object>{'precise': false};

    test('asks the platform for the precise permission and search', () async {
      await read(precise: true);

      expect(phone.arguments['authorize'], precisely);
      expect(phone.arguments['lastFix'], precisely);
      expect(phone.arguments['fix'], precisely);
    });

    test('is not what a read asks for by itself', () async {
      await read();

      expect(phone.arguments['authorize'], coarsely);
      expect(phone.arguments['lastFix'], coarsely);
      expect(phone.arguments['fix'], coarsely);
    });

    test('takes a known position that is within 100 m', () async {
      phone.lastFix = FakeLocationPlatform.position(latitude: 1, longitude: 2);

      final LocationReading reading = await read(precise: true);

      expect((reading as LocationFound).latitude, 1);
      expect(phone.count('fix'), 0);
    });

    test('reads anew past a known position coarser than 100 m', () async {
      phone.lastFix = FakeLocationPlatform.position(
        latitude: 1,
        longitude: 2,
        accuracy: 101,
      );

      final LocationReading reading = await read(precise: true);

      expect((reading as LocationFound).latitude, 41);
      expect(phone.count('fix'), 1);
    });

    test('leaves a coarse read any known position', () async {
      phone.lastFix = FakeLocationPlatform.position(
        latitude: 1,
        longitude: 2,
        accuracy: 2000,
      );

      final LocationReading reading = await read();

      expect((reading as LocationFound).latitude, 1);
    });

    test('answers what an approximate grant gives', () async {
      phone.fix = FakeLocationPlatform.position(
        latitude: 41,
        longitude: 29,
        accuracy: 2000,
      );

      final LocationReading reading = await read(precise: true);

      expect((reading as LocationFound).accuracyMeters, 2000);
    });

    test('is what a coarse call that overlaps it joins', () async {
      phone.gates['authorize'] = Completer<void>();

      final Future<LocationReading> first = read(precise: true);
      final Future<LocationReading> second = read();
      await pumpEventQueue();
      phone.gates['authorize']!.complete();

      expect(await first, await second);
      expect(phone.count('authorize'), 1);
      expect(phone.arguments['authorize'], precisely);
    });

    test('never takes the answer of a coarse read under way', () async {
      phone.gates['authorize'] = Completer<void>();

      final Future<LocationReading> coarse = read();
      final Future<LocationReading> precise = read(precise: true);
      final Future<LocationReading> joined = read(precise: true);
      final Future<LocationReading> late = read();
      await pumpEventQueue();
      expect(phone.count('authorize'), 1);

      phone.gates['authorize']!.complete();
      await Future.wait(<Future<LocationReading>>[
        coarse,
        precise,
        joined,
        late,
      ]);

      expect(phone.count('authorize'), 2);
      expect(phone.count('fix'), 2);
      expect(phone.arguments['authorize'], precisely);

      await read();
      expect(phone.count('authorize'), 3);
    });

    for (final (LocationMissing no, bool? isOn, String authorization)
        in <(LocationMissing, bool?, String)>[
          (LocationMissing.refused, true, 'refused'),
          (LocationMissing.refusedForGood, true, 'refusedForGood'),
          (LocationMissing.switchedOff, false, 'granted'),
          (LocationMissing.unsupported, null, 'granted'),
        ]) {
      test('does not ask again right after a coarse read got $no', () async {
        phone
          ..isOn = isOn
          ..authorization = authorization
          ..gates['isOn'] = Completer<void>();

        final Future<LocationReading> coarse = read();
        final Future<LocationReading> precise = read(precise: true);
        phone.gates['isOn']!.complete();

        expect(await coarse, no);
        expect(await precise, no);
        expect(phone.count('isOn'), 1);
      });
    }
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

    testWidgets('answers the coarser position a precise search held back', (
      tester,
    ) async {
      phone
        ..slow = true
        ..held = FakeLocationPlatform.position(
          latitude: 41,
          longitude: 29,
          accuracy: 900,
        );
      LocationReading? reading;

      unawaited(
        read(
          timeout: const Duration(seconds: 5),
          precise: true,
        ).then((r) => reading = r),
      );
      await tester.pump(const Duration(seconds: 6));

      expect(
        reading,
        const LocationFound(latitude: 41, longitude: 29, accuracyMeters: 900),
      );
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

    testWidgets('gives up a coarser position held back', (tester) async {
      await move(tester, AppLifecycleState.resumed);
      phone
        ..slow = true
        ..held = FakeLocationPlatform.position(
          latitude: 41,
          longitude: 29,
          accuracy: 900,
        );
      LocationReading? reading;

      unawaited(read(precise: true).then((r) => reading = r));
      await tester.pump();
      await move(tester, AppLifecycleState.inactive);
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
      final List<(Duration, Duration, bool)> asked =
          <(Duration, Duration, bool)>[];
      final Completer<LocationReading> browser = Completer<LocationReading>();
      source = DeviceLocationSource(
        isWeb: true,
        browser: ({required timeout, required maxAge, required precise}) {
          asked.add((timeout, maxAge, precise));
          return browser.future;
        },
      );

      final Future<LocationReading> first = read();
      final Future<LocationReading> second = read();
      browser.complete(LocationMissing.refused);

      expect(await first, LocationMissing.refused);
      expect(await second, LocationMissing.refused);
      expect(asked, <(Duration, Duration, bool)>[
        (const Duration(seconds: 15), const Duration(minutes: 2), false),
      ]);
      expect(await source.openSettings(), isFalse);
      expect(phone.calls, isEmpty);
    });

    testWidgets('leaves a read its prompt never answers behind', (
      tester,
    ) async {
      // A browser can hide its prompt without calling back.
      final List<Completer<LocationReading>> asked =
          <Completer<LocationReading>>[];
      source = DeviceLocationSource(
        isWeb: true,
        browser: ({required timeout, required maxAge, required precise}) {
          asked.add(Completer<LocationReading>());
          return asked.last.future;
        },
      );
      LocationReading? first;
      LocationReading? second;
      LocationReading? third;

      unawaited(read().then((r) => first = r));
      await tester.pump(const Duration(seconds: 14));
      unawaited(read().then((r) => second = r));
      expect(asked, hasLength(1));

      await tester.pump(const Duration(seconds: 2));
      unawaited(read().then((r) => third = r));
      expect(asked, hasLength(2));

      // The late answer ends its own calls and leaves the new read shared.
      asked.first.complete(LocationMissing.refused);
      await tester.pump();
      expect(first, LocationMissing.refused);
      expect(second, LocationMissing.refused);
      expect(third, isNull);
      unawaited(read());
      expect(asked, hasLength(2));

      asked.last.complete(LocationMissing.switchedOff);
      await tester.pump();
      expect(third, LocationMissing.switchedOff);
    });

    test('takes no cached position for a precise read', () async {
      // The browser cannot say how accurate its cache is before it answers.
      final List<(Duration, bool)> asked = <(Duration, bool)>[];
      source = DeviceLocationSource(
        isWeb: true,
        browser: ({required timeout, required maxAge, required precise}) async {
          asked.add((maxAge, precise));
          return LocationMissing.unavailable;
        },
      );

      await read(precise: true);

      expect(asked, <(Duration, bool)>[(Duration.zero, true)]);
    });
  });
}
