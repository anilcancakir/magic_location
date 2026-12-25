import CoreLocation
import Flutter
import UIKit

/// The iOS half of `magic_location`, on the channel of that name.
///
/// It asks for the location while the app is in use and reads one position with
/// `requestLocation`. What the answers mean, and in which order they are asked,
/// is decided in Dart.
public final class MagicLocationPlugin: NSObject, FlutterPlugin, CLLocationManagerDelegate {
  /// One `authorize` call that is not answered yet.
  private struct Authorization {
    /// Names the text to ask for the precise location with. Nil leaves the
    /// accuracy as it is.
    let purposeKey: String?

    let result: FlutterResult
  }

  private lazy var manager: CLLocationManager = {
    let manager = CLLocationManager()
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    manager.delegate = self
    return manager
  }()

  /// How long after the app is active again the permission delegate has to
  /// report, before the dialog counts as dropped.
  private static let answerDelay: TimeInterval = 1

  /// Who waits for the permission dialog.
  private var authorizing: [Authorization] = []

  /// Who waits for the precise location dialog. Only its completion handler
  /// answers them: the permission delegate also reports as the manager is made
  /// and as the accuracy changes, while that dialog is still up.
  private var upgrading: [FlutterResult] = []

  /// The check for a dropped dialog that is due.
  private var dropCheck: DispatchWorkItem?

  /// Who waits for the one search under way.
  private var fixing: FlutterResult?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "magic_location", binaryMessenger: registrar.messenger())
    let plugin = MagicLocationPlugin()
    registrar.addMethodCallDelegate(plugin, channel: channel)

    // Only a published plugin is told that its engine goes away.
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    // A result of an engine that is gone is not answered any more.
    _ = stopAuthorizing()
    upgrading = []
    cancel()
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isOn":
      // Apple warns that this call can block, so it leaves the main thread.
      DispatchQueue.global(qos: .userInitiated).async {
        let isOn = CLLocationManager.locationServicesEnabled()
        DispatchQueue.main.async { result(isOn) }
      }
    case "authorize":
      let arguments = call.arguments as? [String: Any]
      let isPrecise = arguments?["precise"] as? Bool == true
      let purposeKey = isPrecise ? arguments?["purposeKey"] as? String : nil
      authorize(Authorization(purposeKey: purposeKey, result: result))
    case "status":
      result(currentStatus())
    case "lastFix":
      result(manager.location.flatMap(describe))
    case "fix":
      fix(result)
    case "cancel":
      cancel()
      result(nil)
    case "openSettings":
      openSettings(result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func authorize(_ call: Authorization) {
    // Without the text iOS shows no dialog and never answers.
    let usage = Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription")
    guard let text = usage as? String, !text.isEmpty else {
      call.result(
        FlutterError(
          code: "usage_missing",
          message: "Add NSLocationWhenInUseUsageDescription to ios/Runner/Info.plist, "
            + "saying why the app reads the location.",
          details: nil))
      return
    }

    if let key = call.purposeKey, !hasPurpose(key) {
      call.result(
        FlutterError(
          code: "purpose_missing",
          message: "Add the key \"\(key)\" to NSLocationTemporaryUsageDescriptionDictionary in "
            + "ios/Runner/Info.plist, saying why the app needs the precise location.",
          details: nil))
      return
    }

    guard manager.authorizationStatus == .notDetermined else {
      answer(call)
      return
    }

    if authorizing.isEmpty {
      NotificationCenter.default.addObserver(
        self, selector: #selector(appDidBecomeActive),
        name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    authorizing.append(call)
    manager.requestWhenInUseAuthorization()
  }

  /// Without its text iOS shows no precise location dialog.
  private func hasPurpose(_ key: String) -> Bool {
    let purposes = Bundle.main.object(
      forInfoDictionaryKey: "NSLocationTemporaryUsageDescriptionDictionary")
    guard let text = (purposes as? [String: Any])?[key] as? String else { return false }

    return !text.isEmpty
  }

  public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    // Also sent as the manager is made, while nobody has answered yet.
    guard manager.authorizationStatus != .notDetermined else { return }

    stopAuthorizing().forEach(answer)
  }

  /// iOS can drop the dialog when the person leaves the app, and then calls no
  /// delegate. The dialog itself also ends with this notification, a moment
  /// before the delegate reports, so the status is only looked at later.
  @objc private func appDidBecomeActive() {
    dropCheck?.cancel()
    let check = DispatchWorkItem { [weak self] in self?.checkForDroppedDialog() }
    dropCheck = check
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerDelay, execute: check)
  }

  private func checkForDroppedDialog() {
    // Inactive again: the dialog is up, or the app left, and the next
    // activation checks anew.
    guard UIApplication.shared.applicationState == .active else { return }

    guard manager.authorizationStatus == .notDetermined else {
      stopAuthorizing().forEach(answer)
      return
    }

    let dropped = FlutterError(
      code: "interrupted", message: "The permission dialog was dropped without an answer.",
      details: nil)
    stopAuthorizing().forEach { $0.result(dropped) }
  }

  /// Forgets the wait for the dialog, so that the next `authorize` asks anew.
  /// Whoever waited is the caller's to answer, once.
  private func stopAuthorizing() -> [Authorization] {
    dropCheck?.cancel()
    dropCheck = nil
    NotificationCenter.default.removeObserver(
      self, name: UIApplication.didBecomeActiveNotification, object: nil)

    let waiting = authorizing
    authorizing = []
    return waiting
  }

  /// Answers a call once the person has decided. iOS never asks twice, so a
  /// refusal is for good.
  private func answer(_ call: Authorization) {
    switch manager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways:
      grant(call)
    case .restricted:
      call.result("restricted")
    default:
      call.result("refusedForGood")
    }
  }

  /// Answers "granted", after the precise location dialog where the call asks
  /// for it and the app has the approximate location only.
  private func grant(_ call: Authorization) {
    guard let key = call.purposeKey, manager.accuracyAuthorization == .reducedAccuracy else {
      call.result("granted")
      return
    }

    upgrading.append(call.result)
    guard upgrading.count == 1 else { return }

    // Declined or not shown, the approximate location is still there to read.
    // iOS always calls this, on the thread the manager was made on.
    manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: key) { [weak self] _ in
      self?.finishUpgrade()
    }
  }

  private func finishUpgrade() {
    let waiting = upgrading
    upgrading = []
    waiting.forEach { $0("granted") }
  }

  /// Where the permission stands, without asking.
  private func currentStatus() -> String {
    switch manager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways:
      return manager.accuracyAuthorization == .fullAccuracy ? "precise" : "approximate"
    case .notDetermined:
      return "askable"
    case .restricted:
      return "restricted"
    default:
      return "refusedForGood"
    }
  }

  private func fix(_ result: @escaping FlutterResult) {
    cancel()
    fixing = result
    manager.requestLocation()
  }

  /// Stops the search and answers it with nil.
  private func cancel() {
    guard fixing != nil else { return }

    manager.stopUpdatingLocation()
    finish(nil)
  }

  public func locationManager(
    _ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]
  ) {
    finish(locations.last.flatMap(describe))
  }

  public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    finish(nil)
  }

  private func finish(_ position: [String: Any]?) {
    let waiting = fixing
    fixing = nil
    waiting?(position)
  }

  /// Nil for a location whose accuracy says that it is not one.
  private func describe(_ location: CLLocation) -> [String: Any]? {
    guard location.horizontalAccuracy >= 0 else { return nil }

    var position: [String: Any] = [
      "latitude": location.coordinate.latitude,
      "longitude": location.coordinate.longitude,
      "accuracy": location.horizontalAccuracy,
      "age": Int(max(0, -location.timestamp.timeIntervalSinceNow) * 1000),
    ]
    // Left out where iOS does not know the source.
    position["mocked"] = location.sourceInformation?.isSimulatedBySoftware

    return position
  }

  private func openSettings(_ result: @escaping FlutterResult) {
    guard let page = URL(string: UIApplication.openSettingsURLString) else {
      result(false)
      return
    }

    UIApplication.shared.open(page, options: [:]) { opened in result(opened) }
  }
}
