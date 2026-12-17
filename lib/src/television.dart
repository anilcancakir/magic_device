import 'package:flutter/foundation.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_device/src/power/android_television.dart';

/// Whether this device is a television: an Android TV or an Apple TV.
///
/// An Apple TV is always one and reports itself as iOS, so it is told apart
/// before [platform] is read. On Android the answer comes from the package's
/// Android plugin (`UiModeManager`), settled once per isolate; a process with
/// no plugin behind the channel answers false. Everywhere else it is false
/// without asking, the web included: no plugin answers there, even in a browser
/// on an Android device.
///
/// [platform] defaults to [defaultTargetPlatform]; a test passes its own.
Future<bool> isTelevision({TargetPlatform? platform}) async {
  if (MagicPlatform.isTvOS) return true;

  if (kIsWeb || (platform ?? defaultTargetPlatform) != TargetPlatform.android) {
    return false;
  }

  return isAndroidTelevision();
}
