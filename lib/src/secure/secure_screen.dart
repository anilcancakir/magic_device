import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps a sensitive screen out of the system app switcher while it is the one
/// showing, and on Android out of screenshots and recordings too.
///
/// Drives `magic_device/secure_screen`, which the package's Android and iOS
/// plugins register on their own: the host needs no edit. Android sets
/// `FLAG_SECURE` on the activity's window. iOS cannot block a screenshot or a
/// recording; it covers the window with the app's launch screen from the moment
/// the app stops being active until it is active again. Anywhere else this
/// only builds [child].
///
/// The protection belongs to the whole window, and is held while this widget
/// is mounted and its [TickerMode] is enabled. A [Navigator] turns the ticker
/// mode off for a page an opaque route covers and leaves it on under a dialog
/// or a sheet, so a covered page lets go, takes it back as the route above
/// starts to leave, and a page behind a dialog stays protected. Nested and
/// overlapping screens keep it on until the last lets go.
///
/// ```dart
/// SecureScreen(child: OtpView())
/// ```
class SecureScreen extends StatefulWidget {
  const SecureScreen({super.key, required this.child});

  final Widget child;

  /// Forgets every holder, one still mounted included, without telling the
  /// platform, so the next test starts from an unprotected window.
  @visibleForTesting
  static void resetProtection() => _Protection.reset();

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (TickerMode.valuesOf(context).enabled) {
      _Protection.hold(this);
    } else {
      _Protection.release(this);
    }
  }

  @override
  void dispose() {
    _Protection.release(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Who holds the window's one protection, and what the platform was last told.
abstract final class _Protection {
  static const MethodChannel _channel = MethodChannel(
    'magic_device/secure_screen',
  );

  static final Set<Object> _holders = {};

  static bool _on = false;

  /// Turns the protection on at once: a frame may be painted right after.
  static void hold(Object holder) {
    _holders.add(holder);
    if (_on) return;

    _on = true;
    unawaited(_send(true));
  }

  /// Lets go of [holder], and settles after the current frame's build: the
  /// screen that takes over may be built after this one let go, and an off and
  /// on between them would flicker.
  static void release(Object holder) {
    if (!_holders.remove(holder) || _holders.isNotEmpty) return;

    scheduleMicrotask(_settle);
  }

  static void reset() {
    _holders.clear();
    _on = false;
  }

  static void _settle() {
    if (!_on || _holders.isNotEmpty) return;

    _on = false;
    unawaited(_send(false));
  }

  static Future<void> _send(bool secure) async {
    if (!_hasNativeHalf) return;

    try {
      await _channel.invokeMethod<void>('setSecure', secure);
    } on MissingPluginException {
      // A widget test, or a host that stripped the native half: there is no
      // window to protect, and the screen still has to work.
      return;
    } on PlatformException catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'magic_device',
          context: ErrorDescription(
            'while turning the screen protection ${secure ? 'on' : 'off'}',
          ),
        ),
      );
    }
  }

  static bool get _hasNativeHalf =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}
