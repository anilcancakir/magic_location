/// One reading of where the person stands, on Android, iOS and the web,
/// approximate unless the app asks for a precise one.
///
/// `Whereabouts.read` asks for the permission when it was never answered and
/// reads one position, `Whereabouts.status` says what it would meet without
/// asking; `Whereabouts.fake` stands in for the device in a test.
library;

export 'src/facades/fake_whereabouts.dart';
export 'src/facades/whereabouts.dart';
export 'src/location_reading.dart';
export 'src/location_status.dart';
