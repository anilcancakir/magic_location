# Testing

Test code that reads the location without a device or a mocking library: `Whereabouts.fake` answers what you say and counts what was asked.

- [Faking a Reading](#faking-a-reading)
- [Assertions](#assertions)
- [Resetting the Static](#resetting-the-static)
- [Related Documentation](#related-documentation)

<a name="faking-a-reading"></a>
## Faking a Reading

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_location/magic_location.dart';

void main() {
  tearDown(Whereabouts.unfake);

  test('a refusal for good opens the settings', () async {
    final FakeWhereabouts whereabouts = Whereabouts.fake(
      LocationMissing.refusedForGood,
    );

    if (await Whereabouts.read() == LocationMissing.refusedForGood) {
      await Whereabouts.openSettings();
    }

    whereabouts.assertRead();
    whereabouts.assertSettingsOpened();

    whereabouts.answer = const LocationFound(
      latitude: 41.01,
      longitude: 28.97,
      accuracyMeters: 100,
    );
    expect(await Whereabouts.read(), isA<LocationFound>());
    expect(whereabouts.readCount, 2);
  });
}
```

| Member | Meaning |
|:-------|:--------|
| `answer` | What `read` answers from now on |
| `opensSettings` | What `openSettings` answers, `true` at first |
| `readCount` | How often `read` was called |
| `lastReadWasPrecise` | Whether the last `read` passed `precise: true` |
| `openSettingsCount` | How often `openSettings` was called |

The fake answers at once: it has no permission dialog, no timeout and no sharing of calls.

<a name="assertions"></a>
## Assertions

Each assertion throws an `AssertionError` that says what happened instead.

| Assertion | Passes when |
|:----------|:------------|
| `assertRead()` | The app called `Whereabouts.read` |
| `assertPreciseRead()` | The last `Whereabouts.read` passed `precise: true` |
| `assertNothingRead()` | The app never called it |
| `assertSettingsOpened()` | The app called `Whereabouts.openSettings` |

<a name="resetting-the-static"></a>
## Resetting the Static

The fake is a static and stays until `Whereabouts.unfake()`, so call that in `tearDown`. In a Magic app, `Magic.flush()` does not remove it. Install the fake before the code under test runs: without it `Whereabouts` calls the package's platform channel, which nothing answers in a test.

<a name="related-documentation"></a>
## Related Documentation

- [Location](../basics/location.md): the facade under test and its answers.
- [Installation](../getting-started/installation.md): setting the package up.
