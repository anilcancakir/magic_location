import CoreLocation
import Flutter
import UIKit

/// The iOS half of `magic_location`, on the channel of that name.
///
/// It asks for the location while the app is in use and reads one position with
/// `requestLocation`. What the answers mean, and in which order they are asked,
/// is decided in Dart.
public final class MagicLocationPlugin: NSObject, FlutterPlugin, CLLocationManagerDelegate {
  private lazy var manager: CLLocationManager = {
    let manager = CLLocationManager()
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    manager.delegate = self
    return manager
  }()

  /// Who waits for the permission dialog. They share the one answer.
  private var authorizing: [FlutterResult] = []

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
    authorizing = []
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
      authorize(result)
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

  private func authorize(_ result: @escaping FlutterResult) {
    // Without the text iOS shows no dialog and never answers.
    let usage = Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription")
    guard let text = usage as? String, !text.isEmpty else {
      result(
        FlutterError(
          code: "usage_missing",
          message: "Add NSLocationWhenInUseUsageDescription to ios/Runner/Info.plist, "
            + "saying why the app reads the location.",
          details: nil))
      return
    }

    guard manager.authorizationStatus == .notDetermined else {
      result(answer(manager.authorizationStatus))
      return
    }

    authorizing.append(result)
    manager.requestWhenInUseAuthorization()
  }

  public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    // Also sent as the manager is made, while nobody has answered yet.
    guard manager.authorizationStatus != .notDetermined else { return }

    let waiting = authorizing
    authorizing = []
    waiting.forEach { $0(answer(manager.authorizationStatus)) }
  }

  /// iOS never asks twice, so a refusal is for good.
  private func answer(_ status: CLAuthorizationStatus) -> String {
    switch status {
    case .authorizedWhenInUse, .authorizedAlways:
      return "granted"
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

    return [
      "latitude": location.coordinate.latitude,
      "longitude": location.coordinate.longitude,
      "accuracy": location.horizontalAccuracy,
      "age": Int(max(0, -location.timestamp.timeIntervalSinceNow) * 1000),
    ]
  }

  private func openSettings(_ result: @escaping FlutterResult) {
    guard let page = URL(string: UIApplication.openSettingsURLString) else {
      result(false)
      return
    }

    UIApplication.shared.open(page, options: [:]) { opened in result(opened) }
  }
}
