/// One reading and the permission status through the browser, or `unsupported`
/// in a build without one.
library;

export 'browser_reading_stub.dart'
    if (dart.library.js_interop) 'browser_reading_web.dart';
