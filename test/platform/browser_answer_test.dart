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
}
