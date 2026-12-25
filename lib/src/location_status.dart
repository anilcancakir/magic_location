/// What `Whereabouts.status` answers: what a `Whereabouts.read` would meet now.
enum LocationStatus {
  /// The permission is granted for the precise location.
  precise,

  /// The permission is granted for the approximate location at least. A browser
  /// does not say which, so a granted web permission is always this one.
  approximate,

  /// The next `Whereabouts.read` may show the system's dialog: never asked, a
  /// refusal the system asks again about, a dialog closed without an answer, or
  /// a browser that cannot say.
  askable,

  /// The person said no and the system will not ask again: only the settings
  /// change that. On Android this can be out of date after the person picked
  /// "Ask every time" there, so let a tap call `Whereabouts.read` all the same.
  refusedForGood,

  /// Location services are off for the whole device. The page
  /// `Whereabouts.openSettings` opens has no switch for them.
  switchedOff,

  /// No position here however often the app reads: a platform the package does
  /// not read on, a device without location hardware, a restriction on the
  /// device (iOS), a browser without geolocation or a page that is not secure.
  unsupported,
}
