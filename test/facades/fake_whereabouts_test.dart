import 'package:flutter_test/flutter_test.dart';
import 'package:magic_location/magic_location.dart';

void main() {
  tearDown(Whereabouts.unfake);

  test('answers what it was given, and what it is given later', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.switchedOff);

    expect(await Whereabouts.read(), LocationMissing.switchedOff);

    fake.answer = LocationMissing.refused;
    expect(await Whereabouts.read(), LocationMissing.refused);
    expect(fake.readCount, 2);
  });

  test('records whether the last read was precise', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.refused);

    expect(fake.lastReadWasPrecise, isFalse);
    expect(fake.assertPreciseRead, throwsAssertionError);

    await Whereabouts.read(precise: true);
    expect(fake.lastReadWasPrecise, isTrue);
    fake.assertPreciseRead();

    await Whereabouts.read();
    expect(fake.lastReadWasPrecise, isFalse);
    expect(fake.assertPreciseRead, throwsAssertionError);
  });

  test('answers the status it was given, without counting a read', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.refused);

    expect(await Whereabouts.status(), LocationStatus.askable);
    fake.currentStatus = LocationStatus.precise;
    expect(await Whereabouts.status(), LocationStatus.precise);

    expect(fake.readCount, 0);
  });

  test('records the purpose key of the last read', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.refused);
    expect(fake.lastPurposeKey, isNull);

    await Whereabouts.read(precise: true, purposeKey: 'near');
    expect(fake.lastPurposeKey, 'near');

    await Whereabouts.read();
    expect(fake.lastPurposeKey, isNull);
  });

  test('records the settings and answers whether they opened', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.refused);

    expect(await Whereabouts.openSettings(), isTrue);
    fake.opensSettings = false;
    expect(await Whereabouts.openSettings(), isFalse);

    expect(fake.openSettingsCount, 2);
    fake.assertSettingsOpened();
  });

  test('the assertions say what did not happen', () async {
    final FakeWhereabouts fake = Whereabouts.fake(LocationMissing.refused);

    fake.assertNothingRead();
    expect(fake.assertRead, throwsAssertionError);
    expect(fake.assertSettingsOpened, throwsAssertionError);

    await Whereabouts.read();

    fake.assertRead();
    expect(fake.assertNothingRead, throwsAssertionError);
  });
}
