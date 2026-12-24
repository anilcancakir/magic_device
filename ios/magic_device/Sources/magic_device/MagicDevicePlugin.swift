import Flutter
import UIKit

/// Answers `magic_device/secure_screen`, the channel `SecureScreen` drives, for
/// the window that holds the Flutter view.
///
/// iOS has no way to refuse a screenshot or a recording. What it does offer is
/// the moment before the app switcher takes its picture: while protected, the
/// window is covered from the app stopping being active until it is active
/// again. The two application notifications are posted in a scene-based host
/// and in an app-delegate one alike. They speak for the app as a whole, so a
/// host with several windows, where one can leave while another stays active,
/// is not supported.
///
/// The window is looked up when the cover goes up rather than captured at
/// registration, which can run before the view sits in a window.
///
/// Answers `describe` on `magic_device/info`, the channel `DeviceInfo` reads,
/// too. `NotificationPermission` answers a channel of its own.
public final class MagicDevicePlugin: NSObject, FlutterPlugin {
  /// Weak because the engine owns the registrar, and the registrar's channel
  /// owns this plugin.
  private weak var registrar: FlutterPluginRegistrar?

  /// What the Dart side last asked for.
  private var secure = false

  /// The cover over the window, while there is one.
  private var cover: UIView?

  private init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
  }

  /// An engine that goes while the app is inactive must not leave its host's
  /// window covered. The observers go with the object.
  deinit {
    cover?.removeFromSuperview()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "magic_device/secure_screen",
      binaryMessenger: registrar.messenger()
    )
    let instance = MagicDevicePlugin(registrar: registrar)
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addMethodCallDelegate(
      instance,
      channel: FlutterMethodChannel(
        name: "magic_device/info",
        binaryMessenger: registrar.messenger()
      )
    )
    FlutterMethodChannel(
      name: "magic_device/notification_permission",
      binaryMessenger: registrar.messenger()
    ).setMethodCallHandler(NotificationPermission.handle)
    instance.observeActivity()
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setSecure":
      secure = call.arguments as? Bool ?? false
      if !secure {
        hideCover()
      } else if UIApplication.shared.applicationState != .active {
        showCover()
      }
      result(nil)

    case "describe":
      // From iOS 16 the name is the generic model unless the app holds the
      // com.apple.developer.device-information.user-assigned-device-name
      // entitlement.
      result(["name": UIDevice.current.name, "model": UIDevice.current.model])

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func observeActivity() {
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(willResignActive),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(didBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
  }

  @objc private func willResignActive() {
    if secure { showCover() }
  }

  @objc private func didBecomeActive() {
    hideCover()
  }

  private func showCover() {
    guard cover == nil, let window = registrar?.viewController?.viewIfLoaded?.window else {
      return
    }

    let cover = makeCover(frame: window.bounds)
    window.addSubview(cover)
    self.cover = cover
  }

  private func hideCover() {
    cover?.removeFromSuperview()
    cover = nil
  }

  /// The app's own launch screen on an opaque backing, so a launch screen with
  /// a clear background still hides what is under it.
  private func makeCover(frame: CGRect) -> UIView {
    let cover = UIView(frame: frame)
    cover.backgroundColor = .systemBackground
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    // Above a view the host adds or presents while the cover is up. Core
    // Animation takes a Float's range here, not a CGFloat's.
    cover.layer.zPosition = CGFloat(Float.greatestFiniteMagnitude)

    if let launchScreen = launchScreen() {
      launchScreen.frame = cover.bounds
      launchScreen.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      cover.addSubview(launchScreen)
    }

    return cover
  }

  /// The view of the storyboard `UILaunchStoryboardName` names, or nil. The key
  /// may also name a xib, and `UIStoryboard` raises on a name it cannot find,
  /// so the compiled storyboard is looked up first.
  private func launchScreen() -> UIView? {
    guard
      let name = Bundle.main.object(forInfoDictionaryKey: "UILaunchStoryboardName") as? String,
      Bundle.main.url(forResource: name, withExtension: "storyboardc") != nil
    else {
      return nil
    }

    return UIStoryboard(name: name, bundle: .main).instantiateInitialViewController()?.view
  }
}
