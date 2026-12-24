# NotificationPermission

Read the system's notification permission and ask for it, without a push service: whether notifications are blocked, and one call that asks or opens the settings.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Android Setup](#android-setup)
- [What allow() Does](#what-allow-does)
- [What Each Platform Answers](#what-each-platform-answers)
- [Errors](#errors)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

Ask from something the person tapped, so the dialog has a reason. On Android, [declare the permission](#android-setup) first.

```dart
import 'package:magic_device/magic_device.dart';

/// Turns reminders on, or answers false when the system keeps them off.
Future<bool> turnOnReminders() async {
  if (!await NotificationPermission.blocked()) return true;

  return NotificationPermission.allow();
}
```

<a name="quick-reference"></a>
## Quick Reference

| Member | Type | Meaning |
|:-------|:-----|:--------|
| `NotificationPermission.status()` | `Future<NotificationPermissionStatus>` | What the system says now. Shows nothing. |
| `NotificationPermission.blocked()` | `Future<bool>` | Whether the system keeps notifications off, also when it was never asked. |
| `NotificationPermission.allow()` | `Future<bool>` | Asks, or opens the settings when the system will not ask again. Whether notifications are allowed now. |
| `NotificationPermission.settingsTimeout` | `Duration` | 2 seconds: how long `allow()` waits for the settings to take the app's place. |
| `NotificationPermission.debugStatusOverride` | `NotificationPermissionStatus?` | Test-only: fixes every answer. |

| `NotificationPermissionStatus` | Meaning |
|:-------------------------------|:--------|
| `allowed` | On. Provisional and ephemeral authorisation on iOS count. |
| `askable` | Off, and the system still shows its dialog: never asked, or on Android turned down once or switched off in the settings. |
| `refused` | Off, and only the settings turn it on. Android has [exceptions](#what-each-platform-answers), such as a first dialog swiped away. |

Every call reads the system again, so a change made in the settings is in the next answer.

<a name="android-setup"></a>
## Android Setup

Android 13 and later need the permission in the app's own `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
</manifest>
```

The package does not declare it, because a plugin's manifest is merged into every app that depends on it, and an app that only reads `DevicePower` should not carry a notification permission. iOS and macOS need no entry.

Without the line, on Android 13 or later and in an app that targets it, the status is `refused`, `allow()` answers `false` and opens nothing, and `FlutterError.reportError` names the missing line on every read. On an older Android, or with an older target, the line is not checked: the status says whether notifications are on, and `allow()` can open the settings.

<a name="what-allow-does"></a>
## What allow() Does

| Before the call | What happens | Answer |
|:----------------|:-------------|:-------|
| `allowed` | Nothing is shown | `true` |
| `askable` | The system's dialog, once | What the person chose. A refusal opens nothing on top of it. |
| `refused` | The app's notification settings open | The state read again once the app is back in front |

The visit to the settings has no time limit: the future completes when the person comes back, which may be much later or, when the system ends the app meanwhile, never. Do not hold a full-screen spinner on it. When the app has not left the front within `settingsTimeout`, for example because the settings opened beside it on a tablet, the state is read at that moment, so read `blocked()` again when the page is next shown.

Calls that overlap share one dialog, or one visit, and its answer.

On iOS and macOS the request is for alerts, badges and sounds. macOS asks with a banner, not a modal dialog. The person can ignore it and the question then waits in Notification Center, so `allow()` can stay pending for as long: hold no spinner on it either.

<a name="what-each-platform-answers"></a>
## What Each Platform Answers

| Platform | Source |
|:---------|:-------|
| iOS 15.0 or later | `UNUserNotificationCenter`. The settings open at the app's notifications from iOS 16, and at the app's page on iOS 15. |
| macOS | `UNUserNotificationCenter`, which asks with a banner. The settings open at the Notifications pane. |
| Android 13 or later | The `POST_NOTIFICATIONS` runtime permission. |
| Android 12L and earlier, or an app that targets 12L or earlier | Whether notifications are on for the app. The app cannot ask here, so the status is `allowed` or `refused`, never `askable`. |
| Windows, Linux, tvOS | `allowed`: there is nothing to ask. |
| Web | `allowed`. The browser's own notification permission is **not** read. |

Android does not say when a permission is refused for good, so the plugin remembers that it saw a refusal, in private preferences that count for this installation only. Three cases follow from that:

- A person who swipes the first dialog away without choosing counts as having refused. Android would show the dialog again, but the next `allow()` opens the settings.
- When another package asked and was refused for good, the first `status()` can still say `askable`. The first `allow()` then shows nothing and answers `false`, and the next one opens the settings.
- After "Reset app preferences" in Android's settings, a status that was `refused` stays so until it has been read as `allowed` once, although Android would ask again. `allow()` still opens the settings, where the person can switch notifications on.

<a name="errors"></a>
## Errors

| Error | When |
|:------|:-----|
| `PlatformException` `no_activity` | Android: `allow()` needs an activity, and there is none, for example in a background isolate. |
| `PlatformException` `request_failed` | iOS and macOS: the request failed and nothing was decided. The message is the system's own. A refusal is not an error: `allow()` answers `false`. |
| `MissingPluginException` | The native half is not in the build: stop the app and run it again after adding the package. |

They reach the caller, because none of them says whether notifications are on.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Calling `allow()` when the app starts | The system asks only once or twice. Ask when the person turns on something that notifies. |
| Expecting `allow()` to register for push | It asks the system and nothing else. Registering a device stays with the push service. |
| Treating `false` from `allow()` as final | The person can switch notifications on in the settings at any time. Read `blocked()` when the page is shown and when the app resumes. |
| Opening the settings after `allow()` answers `false` | It does so by itself on the next call, once the system will not ask again. |
| Adding `POST_NOTIFICATIONS` to a package of your own | It would reach every app that uses it. Declare it in the app. |
| Reading `allowed` as "a notification will be seen" | A person can still mute one channel, or turn off sounds and alerts. |

<a name="related-documentation"></a>
## Related Documentation

- [Installation](../getting-started/installation.md): requirements and platform support.
- [Testing](../guides/testing.md#notificationpermission): fixing the answer in a test.
