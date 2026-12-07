import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Privacy bridge: keep Luma's private folders out of iCloud/iTunes backups
    // and set their file-protection class.
    let channel = FlutterMethodChannel(
      name: "luma/privacy",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "protectDirectory",
        let arguments = call.arguments as? [String: Any],
        let path = arguments["path"] as? String
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      let strict = arguments["strict"] as? Bool ?? false
      result(LumaPrivacy.protect(path: path, strict: strict))
    }
  }
}

enum LumaPrivacy {
  /// Excludes the folder from backups and applies a file-protection class to it
  /// and to the files already inside. Files created later inherit the folder's class.
  static func protect(path: String, strict: Bool) -> Bool {
    let fileManager = FileManager.default
    guard fileManager.fileExists(atPath: path) else { return false }
    var url = URL(fileURLWithPath: path, isDirectory: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    do {
      try url.setResourceValues(values)
    } catch {
      return false
    }
    let protection: FileProtectionType =
      strict ? .complete : .completeUntilFirstUserAuthentication
    var ok = true
    var targets = [path]
    if let children = try? fileManager.contentsOfDirectory(atPath: path) {
      targets += children.map { (path as NSString).appendingPathComponent($0) }
    }
    for target in targets {
      do {
        try fileManager.setAttributes([.protectionKey: protection], ofItemAtPath: target)
      } catch {
        ok = false
      }
    }
    return ok
  }
}
