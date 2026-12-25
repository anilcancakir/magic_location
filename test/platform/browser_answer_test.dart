import 'package:flutter_test/flutter_test.dart';
import 'package:magic_location/magic_location.dart';
import 'package:magic_location/src/platform/browser_answer.dart';

void main() {
  test('a refusal the site remembers is for good', () {
    expect(missingForBrowserError(1, 'denied'), LocationMissing.refusedForGood);
  });

  test('a prompt the person closed can be shown again', () {
    expect(missingForBrowserError(1, 'prompt'), LocationMissing.refused);
  });

  test('a browser that cannot say leaves the person asked again', () {
    expect(missingForBrowserError(1, null), LocationMissing.refused);
  });

  test('no position and no answer in time are unavailable', () {
    expect(missingForBrowserError(2, 'granted'), LocationMissing.unavailable);
    expect(missingForBrowserError(3, 'granted'), LocationMissing.unavailable);
  });

  for (final (String? permission, LocationStatus status)
      in <(String?, LocationStatus)>[
        ('granted', LocationStatus.approximate),
        ('denied', LocationStatus.refusedForGood),
        ('prompt', LocationStatus.askable),
        (null, LocationStatus.askable),
        ('something new', LocationStatus.askable),
      ]) {
    test('the permission state $permission is $status', () {
      expect(statusForBrowserPermission(permission), status);
    });
  }

  test('the age of a browser position counts from its timestamp', () {
    final DateTime now = DateTime.fromMillisecondsSinceEpoch(10000);

    expect(ageOfBrowserPosition(7500, now), const Duration(milliseconds: 2500));
  });

  test('a browser position stamped in the future is not negative', () {
    final DateTime now = DateTime.fromMillisecondsSinceEpoch(10000);

    expect(ageOfBrowserPosition(10500, now), Duration.zero);
  });
}
