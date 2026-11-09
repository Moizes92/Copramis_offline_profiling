import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    excludeSensitiveDataFromBackup()
    GeneratedPluginRegistrant.register(with: self)
    if let registrar = registrar(forPlugin: "DeviceSecurityPlugin") {
      DeviceSecurityPlugin.register(with: registrar)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func excludeSensitiveDataFromBackup() {
    let fileManager = FileManager.default
    let directories: [FileManager.SearchPathDirectory] = [
      .applicationSupportDirectory,
      .documentDirectory,
    ]

    for directory in directories {
      do {
        var url = try fileManager.url(
          for: directory,
          in: .userDomainMask,
          appropriateFor: nil,
          create: true
        )
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try url.setResourceValues(resourceValues)
      } catch {
        NSLog(
          "Unable to exclude COPRA MIS Offline data from backup: %@",
          error.localizedDescription
        )
      }
    }
  }
}
