import Cocoa
import FlutterMacOS
import UserNotifications

/// Answers `magic_device/notification_permission`, the channel
/// `NotificationPermission` drives.
///
/// The notification centre may call back on any thread, and a channel is
/// answered on the main one.
enum NotificationPermission {
  static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      answerStatus(result)

    case "request":
      request(result)

    case "openSettings":
      result(openSettings())

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func answerStatus(_ result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let status = name(of: settings.authorizationStatus)
      DispatchQueue.main.async { result(status) }
    }
  }

  private static func request(_ result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, error in
      guard let error = error else {
        // Not granted can also mean that nothing was decided, so the state is
        // read rather than concluded.
        answerStatus(result)
        return
      }

      DispatchQueue.main.async {
        result(FlutterError(code: "request_failed", message: error.localizedDescription, details: nil))
      }
    }
  }

  /// Opens the Notifications pane at this app. AppKit has no constant for it as
  /// UIKit does: the pane's identifier is the system's own, and changed with
  /// System Settings in macOS 13.
  private static func openSettings() -> Bool {
    let pane: String
    if #available(macOS 13.0, *) {
      pane = "com.apple.Notifications-Settings.extension"
    } else {
      pane = "com.apple.preference.notifications"
    }

    guard
      let app = Bundle.main.bundleIdentifier,
      let url = URL(string: "x-apple.systempreferences:\(pane)?id=\(app)")
    else {
      return false
    }

    return NSWorkspace.shared.open(url)
  }

  private static func name(of status: UNAuthorizationStatus) -> String {
    switch status {
    case .authorized, .provisional:
      return "allowed"
    case .notDetermined:
      return "askable"
    case .denied:
      return "refused"
    // A state this SDK does not know is not claimed as an allowed one.
    @unknown default:
      return "refused"
    }
  }
}
