import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let key = Self.googleMapsApiKey() {
      GMSServices.provideAPIKey(key)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  /// Maps SDK key from the build's dart-defines (`--dart-define-from-file=env/prod.json`):
  /// GOOGLE_MAPS_API_KEY if set, else the GOOGLE_API_KEY that Places already uses.
  /// Info.plist's `DartDefines` holds Xcode's DART_DEFINES: comma-separated, each base64 "KEY=value".
  private static func googleMapsApiKey() -> String? {
    guard let raw = Bundle.main.object(forInfoDictionaryKey: "DartDefines") as? String else {
      return nil
    }
    var defines: [String: String] = [:]
    for entry in raw.split(separator: ",") {
      guard let data = Data(base64Encoded: String(entry)),
            let pair = String(data: data, encoding: .utf8),
            let eq = pair.firstIndex(of: "=") else { continue }
      defines[String(pair[..<eq])] = String(pair[pair.index(after: eq)...])
    }
    for name in ["GOOGLE_MAPS_API_KEY", "GOOGLE_API_KEY"] {
      if let value = defines[name], !value.isEmpty { return value }
    }
    return nil
  }
}
