/// One reading through the browser, or `unavailable` in a build without one.
library;

export 'browser_reading_stub.dart'
    if (dart.library.js_interop) 'browser_reading_web.dart';
