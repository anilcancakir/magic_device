import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps a sensitive screen out of the system app switcher while it is the one
/// showing, and on Android out of screenshots and recordings too.
///
/// Drives `magic_device/secure_screen`, which the package's Android and iOS
/// plugins register on their own: the host needs no edit. Android sets
/// `FLAG_SECURE` on the activity's window. It is asked for as the screen is
/// built and [child] is not held back, so the first frame can be drawn before
/// the window has taken the flag. iOS cannot block a screenshot or a recording;
/// it covers the window with the app's launch screen from the moment the app
/// stops being active until it is active again, in an app with one window.
/// Anywhere else this only builds [child].
///
/// The protection belongs to the whole window, and is held while this widget
/// is mounted and its [TickerMode] is enabled. A [Navigator] turns the ticker
/// mode off for a page an opaque route covers and leaves it on under a dialog
/// or a sheet, so a covered page lets go, takes it back as the route above
/// starts to leave, and a page behind a dialog stays protected. Nested and
/// overlapping screens keep it on until the last lets go, and it goes off a
/// frame after the one that no longer shows the screen.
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

  /// The turn-off under way, or null. A new holder drops it, and one that was
  /// dropped or replaced finds it is no longer the current one.
  static Object? _turnOff;

  /// Turns the protection on at once: a frame may be painted right after.
  static void hold(Object holder) {
    _holders.add(holder);
    _turnOff = null;
    if (_on) return;

    _on = true;
    unawaited(_send(true));
  }

  /// Lets go of [holder], and turns the protection off once the last is gone
  /// and the display no longer shows it.
  ///
  /// The frame being built is the first without the screen, and at its own
  /// post-frame callback it is only on its way to the rasteriser: until it
  /// lands, the display still holds the secret. So the off goes out at the end
  /// of the frame after it, which is asked for because an app that has gone
  /// still would draw none. With frames paused in the background it waits for
  /// the app to come back, protected.
  static void release(Object holder) {
    if (!_holders.remove(holder) || _holders.isNotEmpty) return;

    final Object turnOff = _turnOff = Object();
    final SchedulerBinding scheduler = SchedulerBinding.instance;

    scheduler.addPostFrameCallback((Duration _) {
      if (!identical(turnOff, _turnOff)) return;

      scheduler.addPostFrameCallback((Duration _) {
        if (!identical(turnOff, _turnOff)) return;

        _turnOff = null;
        _on = false;
        unawaited(_send(false));
      });
      scheduler.scheduleFrame();
    });
  }

  static void reset() {
    _holders.clear();
    _turnOff = null;
    _on = false;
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
