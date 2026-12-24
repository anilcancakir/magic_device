import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_device/src/notifications/notification_permission_status.dart';

/// The system's permission to show this app's notifications: read it, and ask
/// for it, without a push service.
///
/// Drives `magic_device/notification_permission`, which the package's Android,
/// iOS and macOS plugins register on their own. **An Android app that targets
/// Android 13 or later declares `android.permission.POST_NOTIFICATIONS` in its
/// own manifest**: the package does not, so an app that never asks does not
/// carry the permission. Without the line, on Android 13 or later, the status
/// is [NotificationPermissionStatus.refused], and `FlutterError.reportError`
/// says what is missing.
///
/// Windows, Linux, tvOS and the web have nothing to ask here: they answer
/// allowed and never open the channel. A browser's own permission is not read.
///
/// Any other `PlatformException` reaches the caller, and so does the
/// `MissingPluginException` of a build without the plugin: neither may pass for
/// an answer. Call it once Flutter's binding exists.
///
/// ```dart
/// if (await NotificationPermission.blocked()) {
///   final bool allowed = await NotificationPermission.allow();
/// }
/// ```
abstract final class NotificationPermission {
  static const MethodChannel _channel = MethodChannel(
    'magic_device/notification_permission',
  );

  /// How long [allow] waits for the settings to take the app's place. Settings
  /// that open beside the app may never do so, and neither does an app that was
  /// inactive already change state then. [allow] answers with the state at this
  /// moment, which can be false before the person has switched notifications on:
  /// read [blocked] again when the page is next shown.
  static const Duration settingsTimeout = Duration(seconds: 2);

  /// Fixes the answer of every method in tests, on every platform, without the
  /// channel: [allow] then asks nothing and answers whether this is
  /// [NotificationPermissionStatus.allowed]. `null` asks the system. Restore it
  /// in the test's teardown.
  @visibleForTesting
  static NotificationPermissionStatus? debugStatusOverride;

  /// The [allow] under way, which a second call joins.
  static Future<bool>? _allowing;

  /// What the system says now. Read again on every call, because the person can
  /// change it in the settings while the app runs. Asks nothing.
  static Future<NotificationPermissionStatus> status() async {
    final NotificationPermissionStatus? override = debugStatusOverride;
    if (override != null) return override;
    if (!_hasNativeHalf) return NotificationPermissionStatus.allowed;

    try {
      return await _ask('status');
    } on PlatformException catch (error, stack) {
      if (error.code != 'permission_not_declared') rethrow;

      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'magic_device',
          context: ErrorDescription(
            'while reading the notification permission',
          ),
        ),
      );

      return NotificationPermissionStatus.refused;
    }
  }

  /// Whether the system keeps this app's notifications off, also when it was
  /// never asked. Always false on a platform without such a permission.
  static Future<bool> blocked() async =>
      await status() != NotificationPermissionStatus.allowed;

  /// Asks for the permission, and answers whether notifications are allowed
  /// now.
  ///
  /// Allowed already, it answers true and shows nothing. While the system still
  /// asks, it shows its dialog once and answers that; a refusal does not open
  /// the settings on top of it. Refused for good before the call, it opens the
  /// app's notification settings and answers the state read again when the app
  /// is back in front, however long that takes, or after [settingsTimeout] when
  /// the settings never took its place. False at once when they do not open.
  ///
  /// macOS asks with a banner the person can leave waiting in Notification
  /// Center, so the answer can stay out for as long: hold no spinner on it.
  ///
  /// Calls that overlap share one dialog, or one visit to the settings, and its
  /// answer.
  static Future<bool> allow() async {
    final NotificationPermissionStatus? override = debugStatusOverride;
    if (override != null) {
      return override == NotificationPermissionStatus.allowed;
    }

    return _allowing ??= _allow().whenComplete(() => _allowing = null);
  }

  static Future<bool> _allow() async => switch (await status()) {
    NotificationPermissionStatus.allowed => true,
    NotificationPermissionStatus.askable =>
      await _ask('request') == NotificationPermissionStatus.allowed,
    NotificationPermissionStatus.refused => await _allowInSettings(),
  };

  static Future<bool> _allowInSettings() async {
    // Watching starts first: the app can leave before the call has answered.
    final _SettingsVisit visit = _SettingsVisit();

    try {
      final bool? opened = await _channel.invokeMethod<bool>('openSettings');
      if (opened != true) return false;

      await visit.end();
    } finally {
      visit.dispose();
    }

    return !await blocked();
  }

  static Future<NotificationPermissionStatus> _ask(String method) async =>
      NotificationPermissionStatus.values.byName(
        (await _channel.invokeMethod<String>(method))!,
      );

  /// tvOS reports itself as iOS, and the package has no plugin there.
  static bool get _hasNativeHalf =>
      !kIsWeb &&
      !MagicPlatform.isTvOS &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        TargetPlatform.windows ||
        TargetPlatform.linux ||
        TargetPlatform.fuchsia => false,
      };
}

/// One trip to the settings, followed through the app lifecycle: over once the
/// app has left the front and is back.
class _SettingsVisit {
  _SettingsVisit() {
    _lifecycle = AppLifecycleListener(onStateChange: _follow);
  }

  late final AppLifecycleListener _lifecycle;

  final Completer<void> _over = Completer<void>();

  /// Only a change seen during the visit counts. An app that starts it inactive
  /// may turn active before the settings open, which is no return from them.
  bool _left = false;

  Timer? _neverLeft;

  /// Completes when the app is back, or when it has not left within
  /// [NotificationPermission.settingsTimeout].
  Future<void> end() {
    if (!_left) {
      _neverLeft = Timer(NotificationPermission.settingsTimeout, _finish);
    }

    return _over.future;
  }

  void dispose() {
    _neverLeft?.cancel();
    _lifecycle.dispose();
  }

  void _follow(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _left = true;
      _neverLeft?.cancel();
    } else if (_left) {
      _finish();
    }
  }

  void _finish() {
    if (!_over.isCompleted) _over.complete();
  }
}
