import 'package:flutter_test/flutter_test.dart';
import 'package:magic_location/magic_location.dart';

import '../support/fake_location_platform.dart';

const LocationFound _here = LocationFound(
  latitude: 41,
  longitude: 29,
  accuracyMeters: 100,
);

void main() {
  late FakeLocationPlatform phone;

  setUp(() {
    phone = FakeLocationPlatform(
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
    );
  });

  tearDown(() {
    Whereabouts.unfake();
    phone.dispose();
  });

  test('read and openSettings go to the phone', () async {
    expect(await Whereabouts.read(), _here);
    expect(await Whereabouts.openSettings(), isTrue);
    expect(phone.calls, contains('openSettings'));
  });

  test('a precise read reaches the phone as one', () async {
    await Whereabouts.read(precise: true);

    expect(phone.arguments['fix'], <String, Object>{'precise': true});
  });

  test('status goes to the phone and reads nothing', () async {
    phone.status = 'precise';

    expect(await Whereabouts.status(), LocationStatus.precise);
    expect(phone.calls, <String>['isOn', 'status']);
  });

  test('a purpose key reaches the phone with a precise read', () async {
    await Whereabouts.read(precise: true, purposeKey: 'near');

    expect(phone.arguments['authorize'], <String, Object>{
      'precise': true,
      'purposeKey': 'near',
    });
  });

  test('a position rounds its degrees and keeps the rest', () {
    const LocationFound exact = LocationFound(
      latitude: 41.0123456,
      longitude: -29.9876543,
      accuracyMeters: 12,
      isMocked: false,
      age: Duration(seconds: 3),
    );

    expect(
      exact.rounded(3),
      const LocationFound(
        latitude: 41.012,
        longitude: -29.988,
        accuracyMeters: 12,
        isMocked: false,
      ),
    );
    expect(exact.rounded(3).age, const Duration(seconds: 3));
    expect(() => exact.rounded(21), throwsRangeError);
    expect(() => exact.rounded(-1), throwsRangeError);
  });

  test('the mock flag tells two positions apart, the age does not', () {
    const LocationFound mocked = LocationFound(
      latitude: 41,
      longitude: 29,
      accuracyMeters: 100,
      isMocked: true,
    );
    const LocationFound old = LocationFound(
      latitude: 41,
      longitude: 29,
      accuracyMeters: 100,
      age: Duration(seconds: 1),
    );

    expect(_here.isMocked, isNull);
    expect(_here.age, Duration.zero);
    expect(mocked, isNot(_here));
    expect(mocked.hashCode, isNot(_here.hashCode));
    expect(old, _here);
    expect(old.hashCode, _here.hashCode);
  });

  test('a fake stands in until unfake', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.refused);

    expect(await Whereabouts.read(), LocationMissing.refused);
    expect(phone.calls, isEmpty);
    fake.assertRead();

    Whereabouts.unfake();
    expect(await Whereabouts.read(), _here);
  });

  test('a switch over the reading is exhaustive', () {
    String say(LocationReading reading) => switch (reading) {
      LocationFound(:final latitude, :final longitude, :final accuracyMeters) =>
        '$latitude,$longitude,$accuracyMeters',
      LocationMissing.refused => 'refused',
      LocationMissing.refusedForGood => 'for good',
      LocationMissing.switchedOff => 'off',
      LocationMissing.unavailable => 'unavailable',
      LocationMissing.unsupported => 'unsupported',
    };

    expect(say(_here), '41.0,29.0,100.0');
    expect(say(LocationMissing.switchedOff), 'off');
  });

  test('two equal positions are the same reading, and print none of it', () {
    // Not const: equal by value, not by being one canonical object.
    final LocationFound again = LocationFound(
      latitude: _here.latitude,
      longitude: _here.longitude,
      accuracyMeters: _here.accuracyMeters,
    );

    expect(again, _here);
    expect(again.hashCode, _here.hashCode);
    expect(_here, isNot(LocationMissing.unavailable));
    expect('$_here', isNot(contains('41')));
  });
}
