import Flutter
import UIKit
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
      openSettings(result)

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

  private static func openSettings(_ result: @escaping FlutterResult) {
    let page: String
    if #available(iOS 16.0, *) {
      page = UIApplication.openNotificationSettingsURLString
    } else {
      page = UIApplication.openSettingsURLString
    }

    guard let url = URL(string: page) else {
      result(false)
      return
    }

    UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
  }

  private static func name(of status: UNAuthorizationStatus) -> String {
    switch status {
    case .authorized, .provisional, .ephemeral:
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
