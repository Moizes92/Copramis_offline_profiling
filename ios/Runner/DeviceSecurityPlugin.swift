import Flutter
import UIKit

final class DeviceSecurityPlugin: NSObject, FlutterPlugin {
  private static let channelName = "tz.go.copramis_offline/device_security"

  private static let jailbreakPaths = [
    "/Applications/Cydia.app",
    "/Applications/Sileo.app",
    "/Applications/Zebra.app",
    "/Library/MobileSubstrate/MobileSubstrate.dylib",
    "/bin/bash",
    "/etc/apt",
    "/private/var/lib/apt",
    "/usr/sbin/sshd",
    "/var/jb",
  ]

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
      result(["issues": Self.securityIssues()])
    case "openSecuritySettings":
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func securityIssues() -> [String] {
    var issues: [String] = []

    #if targetEnvironment(simulator)
      issues.append("simulator")
    #else
      if isCompromisedDevice() {
        issues.append("compromisedDevice")
      }
    #endif

    #if DEBUG
      issues.append("developmentBuild")
    #endif

    return issues
  }

  private static func isCompromisedDevice() -> Bool {
    if jailbreakPaths.contains(where: FileManager.default.fileExists(atPath:)) {
      return true
    }

    if ProcessInfo.processInfo.environment["DYLD_INSERT_LIBRARIES"] != nil {
      return true
    }

    return canWriteOutsideSandbox()
  }

  private static func canWriteOutsideSandbox() -> Bool {
    let path = "/private/copramis_\(UUID().uuidString)"

    do {
      try Data("security-check".utf8).write(to: URL(fileURLWithPath: path))
      try? FileManager.default.removeItem(atPath: path)
      return true
    } catch {
      return false
    }
  }
}
