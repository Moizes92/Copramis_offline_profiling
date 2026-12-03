import Flutter
import UIKit

final class DeviceSecurityPlugin: NSObject, FlutterPlugin {
  private static let channelName = "tz.go.copramis_offline/device_security"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(DeviceSecurityPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getSecurityStatus":
      // This gate checks Android Developer Options only.
      result(["issues": [String]()])
    case "openSecuritySettings":
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
