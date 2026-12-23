import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_device/src/info/system_name.dart';

/// What the device says about itself, without a permission.
abstract final class DeviceInfo {
  /// Answered by the package's Android, iOS and macOS plugins.
  static const MethodChannel _channel = MethodChannel('magic_device/info');

  /// Replaces the answer of [name] in tests, on every platform. `null` reads
  /// the device. Restore it in the test's teardown.
  @visibleForTesting
  static String? debugNameOverride;

  /// A name a person recognises this device by, for a list of their devices or
  /// a hand-off between two of them.
  ///
  /// **Personal data.** It often holds its owner's name ("Anna's iPhone").
  /// Never log it, and send it only where the feature needs it. The package
  /// itself neither logs nor stores it.
  ///
  /// Android and Android TV answer the name in the system settings, or the
  /// manufacturer and model when there is none. iOS answers `UIDevice.name`,
  /// which from iOS 16 is the generic model ("iPhone") unless the app holds
  /// Apple's user-assigned device name entitlement. macOS answers the computer
  /// name, Windows and Linux the host name, tvOS "Apple TV" and the web the
  /// browser with its system, such as "Chrome (macOS)".
  ///
  /// Never empty, and never throws for a platform that cannot answer: with no
  /// name, no plugin or a failed read it is the platform's own name, "Android",
  /// "iOS", "Mac", "Windows" or "Linux". Read again on every call, because the
  /// owner can rename the device while the app runs.
  ///
  /// [platform] defaults to [defaultTargetPlatform]; a test passes its own.
  static Future<String> name({TargetPlatform? platform}) async {
    final String? override = debugNameOverride;
    if (override != null) return override;

    if (kIsWeb) return readSystemName();
    if (MagicPlatform.isTvOS) return 'Apple TV';

    final TargetPlatform running = platform ?? defaultTargetPlatform;

    return switch (running) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => await _pluginName() ?? _platformName(running),
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => computerName(readSystemName(), running),
    };
  }

  /// [hostName] as a name to show, or the name of [platform] when it says
  /// nothing: `localhost` is what a machine nobody named calls itself.
  @visibleForTesting
  static String computerName(String hostName, TargetPlatform platform) {
    final String? name = _known(hostName);
    if (name == null || name.split('.').first == 'localhost') {
      return _platformName(platform);
    }

    return name;
  }

  /// The name the native half holds, or the manufacturer and model it knows
  /// the device by, or null.
  static Future<String?> _pluginName() async {
    try {
      final Map<String, String?>? device = await _channel
          .invokeMapMethod<String, String?>('describe');

      return _known(device?['name']) ??
          _modelName(_known(device?['manufacturer']), _known(device?['model']));
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on FlutterError {
      // No binding to carry the message (a plain `test()`).
      return null;
    } on StateError {
      // The same case on a platform where the background-isolate messenger is
      // asked instead of the binding.
      return null;
    }
  }

  /// Several makers open the model with their own name ("HTC One"), which then
  /// is not said twice.
  static String? _modelName(String? manufacturer, String? model) {
    if (manufacturer == null) return model;
    if (model == null) return manufacturer;

    return model.toLowerCase().startsWith(manufacturer.toLowerCase())
        ? model
        : '$manufacturer $model';
  }

  /// [value] trimmed, or null when it says nothing. `unknown` is Android's
  /// `Build.UNKNOWN`.
  static String? _known(String? value) {
    final String trimmed = value?.trim() ?? '';

    return trimmed.isEmpty || trimmed == 'unknown' ? null : trimmed;
  }

  static String _platformName(TargetPlatform platform) => switch (platform) {
    TargetPlatform.android => 'Android',
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.macOS => 'Mac',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };
}
