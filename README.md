<p align="center">
  <img src="https://raw.githubusercontent.com/anilcancakir/magic_device/master/.github/logo.png" width="120" alt="Magic Device logo" />
</p>

<h1 align="center">Magic Device</h1>

<p align="center">
  <strong>Know when it is safe to run the heavy job.</strong><br/>
  Whether the device is on mains power, whether the viewer is away, and whether the macOS window is fullscreen.<br/>
  And a widget that keeps a sensitive screen out of the app switcher, and one call that asks for the notification permission. One import.
</p>

<p align="center">
  <a href="https://pub.dev/packages/magic_device"><img src="https://img.shields.io/pub/v/magic_device.svg" alt="pub package"></a>
  <a href="https://github.com/anilcancakir/magic_device/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/anilcancakir/magic_device/ci.yml?branch=master&label=CI" alt="CI"></a>
  <a href="https://codecov.io/gh/anilcancakir/magic_device"><img src="https://codecov.io/gh/anilcancakir/magic_device/graph/badge.svg" alt="codecov"></a>
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://pub.dev/packages/magic_device/score"><img src="https://img.shields.io/pub/points/magic_device" alt="pub points"></a>
</p>

<p align="center">
  <a href="https://anilcancakir.com/magic/docs/device">Documentation</a> ·
  <a href="https://pub.dev/packages/magic_device">pub.dev</a> ·
  <a href="https://github.com/anilcancakir/magic_device/issues">Issues</a>
</p>

## At a glance

| Fact | Value |
|---|---|
| Package | [`magic_device`](https://pub.dev/packages/magic_device) |
| Install | `flutter pub add magic_device` |
| Import | `package:magic_device/magic_device.dart` |
| Entry points | `DevicePower` (mains power, viewer away), `isTelevision()` (television check), `DeviceInfo` (a name for the device), `WindowFullscreen` (macOS window state), `SecureScreen` (Android and iOS screen protection), `NotificationPermission` (the notification permission on Android, iOS and macOS) |
| Platforms | `DevicePower` is Dart over `battery_plus`, plus a small Android plugin that tells it whether the device is a television; system-wide idle on native macOS and Windows only. `DeviceInfo` answers on every platform, desktop and web included. `WindowFullscreen` is macOS only and reports `available == false` elsewhere. `SecureScreen` protects on Android and iOS (15.0 or later) and only builds its child elsewhere. The pubspec declares Android, iOS, Linux, macOS and Windows; a web build runs the same Dart code, but web is not declared, so the pub.dev page carries no web tag. |
| Requires | Dart >=3.13, Flutter >=3.47 (the floors of `magic`) |
| Dependencies | `battery_plus`, `flutter_inactive_timer`, `magic` (the tvOS check); `WindowFullscreen` and `SecureScreen` use the Flutter SDK only, and `NotificationPermission` brings no permission package |
| License | MIT |

## Install

```bash
flutter pub add magic_device
```

`DevicePower` needs no setup: its Android plugin registers itself, so `MainActivity` stays untouched. `WindowFullscreen` registers its own macOS plugin, so a macOS host needs no edit to its Runner either, and `SecureScreen` finds the activity or the window by itself. Only `NotificationPermission` needs something, and only on Android: [one line in the app's manifest](#notificationpermission).

## DevicePower

Two hardware signals a background job can gate on: whether the device draws from the mains, and whether the viewer has been away long enough that the work would not disturb them.

```dart
import 'package:magic_device/magic_device.dart';

final DevicePower power = DevicePower.instance;
power.start();

if (await power.charging && power.idle) {
  // Safe to run the heavy job.
}

power.stop();
```

| Signal | Meaning |
|--------|---------|
| `charging` | On mains power. `full`, `charging` and `connectedNotCharging` count; `discharging` and `unknown` do not. A platform with no battery implementation answers false. |
| `idle` | Away. Native macOS and Windows read the system-wide last-input clock every `pollInterval` (30 seconds) and report idle after `DevicePower.idleThreshold` (2 minutes) without input. Every other platform, web included, reports idle whenever the app lifecycle is anything but `resumed`, immediately and with no threshold, read at `start()` and followed from there. |

Nothing is collected until `start()`, and `stop()` resets `idle` to false.

### Televisions

A batteryless Android TV reports `unknown`, which would read as not charging forever. On Android the default `television` reader asks the package's Android plugin (`UiModeManager` reports the television UI mode) and reuses a settled answer, and a television answers `charging` true without reading the battery, `DevicePower.instance` included. On tvOS, which reports itself as iOS, it answers true without opening the channel, because an Apple TV is always on mains. On every other platform the default `television` reader answers false without opening the channel, and `charging` then reads the battery state. The default is the public `isTelevision()`, so a host asks the same question without its own channel. Pass a `television` predicate to use another signal. In a `testWidgets` body pass `television:`, or a non-Android `platform:`: the platform reply never arrives under `FakeAsync`, and `platform: TargetPlatform.android` alone still asks the plugin.

### Testing

Every platform read except the app lifecycle is a constructor parameter: `batteryState`, `idleDuration`, `platform` and `television`. Drive the lifecycle through the test binding.

## DeviceInfo

A name a person recognises the device by, for a list of their devices or a hand-off from a phone to a television. No permission is needed.

```dart
import 'package:magic_device/magic_device.dart';

final String name = await DeviceInfo.name();
```

| Platform | Answer |
|----------|--------|
| Android, Android TV | The name in the system settings, or the manufacturer and model (`Google Pixel 9`). |
| iOS | `UIDevice.name`: from iOS 16 the generic model (`iPhone`), unless the app holds Apple's user-assigned device name entitlement. |
| tvOS | `Apple TV`: the package has no tvOS plugin to read the name with. |
| macOS | The computer name. |
| Windows, Linux | The host name. |
| Web | The browser with its system, from the user agent (`Chrome (macOS)`), or `Browser` when it is not known. |

It is never empty: with nothing to read it answers the platform's own name (`Android`, `iOS`, `Mac`, `Windows`, `Linux`). **The name is personal data**, since people name a device after themselves: never log it, and send it only when a feature needs it. A test sets `DeviceInfo.debugNameOverride`.

## WindowFullscreen

Whether the macOS window is fullscreen, and the one call that flips it. The package's macOS plugin registers the `magic_device/window` channel itself, so the host's `MainFlutterWindow.swift` stays Flutter's stock one.

```dart
import 'package:magic_device/magic_device.dart';

final WindowFullscreen fullscreen = WindowFullscreen.instance;

if (fullscreen.available) {
  await fullscreen.toggle();
}
```

| Reading | Meaning |
|---------|---------|
| `available` | True on macOS only. Everywhere else `toggle()` sends nothing, so gate the control on it. |
| `active` | Fullscreen, as the window last confirmed (AppKit's did-notification). |
| `target` | Fullscreen or on its way there: moves on the will-notification, so a layout can animate with the window. |
| `transitioning` | Between the two: the window's size changes on every frame. |

The state follows the window, not the calls: the green button, Esc and the Window menu notify listeners just as `toggle()` does, and a window that opens already fullscreen is read once on first use.

`toggle()` is ignored while a press or an animation is under way, so a double press cannot undo itself. It throws a `PlatformException` (`no_window`) when the Flutter view is not in a window, and that refusal releases the press. AppKit silently ignores the call for an app that is not frontmost; when the window posts nothing within `WindowFullscreen.pressTimeout` (1 second), the press ends and the window's state is read again.

Use the one `instance`: the channel takes one handler. A view adds and removes a listener and never disposes it. A test calls `WindowFullscreen.resetInstance()` in `tearDown`.

The `example/` app toggles the window from a button and logs each notification in order.

## SecureScreen

Wrap a screen that must not be readable in the app switcher: a one-time sign-in code, a payment detail.

```dart
import 'package:magic_device/magic_device.dart';

SecureScreen(child: OtpView())
```

| Platform | While the screen is showing |
|----------|-----------------------------|
| Android | `FLAG_SECURE` on the activity's window: blank in the app switcher, and no screenshot or recording. |
| iOS | The app's launch screen covers the window from the moment the app stops being active until it is active again. iOS cannot block a screenshot or a recording, and an iPad app with several windows is not supported. |
| Everywhere else | Builds the child, nothing more. |

There is nothing to switch off. A page that an opaque route covers lets go and takes the protection back as that route starts to leave, a page behind a dialog or a sheet stays protected, and overlapping secure screens keep it on until the last lets go.

## NotificationPermission

Read the system's notification permission and ask for it, without a push service.

```dart
import 'package:magic_device/magic_device.dart';

if (await NotificationPermission.blocked()) {
  final bool allowed = await NotificationPermission.allow();
}
```

An Android app declares the permission in its own `AndroidManifest.xml`; the package does not, so an app that never asks does not carry it:

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

| Call | Answer |
|------|--------|
| `status()` | `allowed`, `askable` (off, and the system still shows its dialog) or `refused` (off, and only the settings turn it on). |
| `blocked()` | Whether the system keeps notifications off, also when it was never asked. |
| `allow()` | Whether notifications are allowed now. It shows the system's dialog once; refused for good before the call, it opens the app's notification settings and reads the state again when the app is back. |

Two exceptions: on Android a first dialog swiped away also reads as `refused`, although Android would still ask, and on macOS the question is a banner that can wait in Notification Center, so `allow()` can stay pending. Hold no spinner on it.

Windows, Linux, tvOS and the web have nothing to ask here: `blocked()` is false, and a browser's own permission is not read. Below Android 13 there is no dialog, so the status is `allowed` or `refused`. A test sets `NotificationPermission.debugStatusOverride`.

## For AI coding agents

Rules for an agent writing code against this package. Each one is a mistake the maintainers already made once.

| Do | Because |
|----|---------|
| Import only `package:magic_device/magic_device.dart` | Everything under `src/` is private. |
| Use `DevicePower.instance`, or build one `DevicePower(...)` when you need to inject a reader; let one component own `start()` and `stop()` | `instance` is shared and `stop()` has no reference count: it resets `idle` to false for every consumer. To fake or replace the battery read, pass `batteryState:` instead of calling `Battery()` yourself. |
| `await power.charging`, read `power.idle` synchronously | `charging` asks the platform; `idle` is cached after `start()`. |
| Leave `television` at its default on Android TV; pass it only for another signal | The default asks `UiModeManager` and reuses a settled answer. A batteryless TV reports `unknown`, which would read as not charging forever. |
| Call `isTelevision()` for a television check outside `DevicePower`; do not carry a host-side TV detector or channel | It is the one implementation behind `DevicePower`'s default, and a second `magic_device/television` reader would drift from it. In a `testWidgets` body pass a non-Android `platform:` or set `MagicPlatform.debugTvOSOverride = true`, or it waits on the Android channel. |
| Never log `DeviceInfo.name()`, send it only when a feature needs it, and never use it as an identifier | It often holds its owner's name, and two devices can share one. |
| Use `WindowFullscreen.instance`, add and remove a listener, never `dispose()` it, and gate the control on `available` | The channel takes one handler, and disposing the shared instance leaves every other reader on a disposed notifier. Non-macOS platforms send nothing. |
| Wrap the sensitive screen itself in `SecureScreen`, not the app; do not add your own `FLAG_SECURE` channel or blur overlay | It follows the route by itself, and the protection covers the whole window while that screen shows. |
| Never promise that `SecureScreen` blocks a screenshot or a recording on iOS | iOS has no way to refuse one; the widget hides the app switcher preview only. |
| Declare `POST_NOTIFICATIONS` in the Android app, call `NotificationPermission.allow()` from a tap, and add no settings button behind its `false` | Without the line Android 13 keeps notifications off, the system asks only once or twice, and the next `allow()` opens the settings by itself. |
| Call `WindowFullscreen.resetInstance()` in `tearDown`; inject the four `DevicePower` readers in tests | No mocking library is needed. |

## Dependencies

`battery_plus` for the battery state (`Battery()` is a singleton in battery_plus 7) and `flutter_inactive_timer` for the desktop idle clock, loaded through a conditional export so `dart:ffi` never reaches the web compiler. The web has no system-wide input clock. `WindowFullscreen` and `SecureScreen` use the Flutter SDK only.

## Links

- [Documentation](https://anilcancakir.com/magic/docs/device/getting-started/installation): installation, `DevicePower`, `DeviceInfo`, `WindowFullscreen`, `SecureScreen`, `NotificationPermission` and testing
- [API reference](https://pub.dev/documentation/magic_device/latest/)
- [llms.txt](llms.txt) and the [agent skill](skills/magic-device/SKILL.md) for AI coding agents: `npx skills add anilcancakir/magic_device`
- [Changelog](CHANGELOG.md)
- [Report an issue](https://github.com/anilcancakir/magic_device/issues)
- [Security policy](SECURITY.md)

## License

MIT, see [LICENSE](LICENSE). Built by [Anılcan Çakır](https://anilcancakir.com).
