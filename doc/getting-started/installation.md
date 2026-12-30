# Installation

Add `magic_device` to a Flutter app, check that it answers, and know what it does not need.

- [Install](#install)
- [Requirements](#requirements)
- [What You Do Not Need](#what-you-do-not-need)
- [Verify](#verify)
- [Platforms](#platforms)
- [Related Documentation](#related-documentation)

<a name="install"></a>
## Install

```bash
flutter pub add magic_device
```

```dart
import 'package:magic_device/magic_device.dart';
```

The barrel is the only import; everything under `src/` is private. `BatteryState` is re-exported from it, so a custom `batteryState` reader names the type without adding `battery_plus` to the app's own dependencies.

<a name="requirements"></a>
## Requirements

| Requirement | Value |
|:------------|:------|
| Dart | `>=3.13.0` (the floor of `magic`) |
| Flutter | `>=3.47.0` (the floor of `magic`) |
| iOS | 15.0 or later |
| Dependencies | `battery_plus`, `flutter_inactive_timer` and `magic` (the tvOS check), pulled in automatically; `WindowFullscreen` and `SecureScreen` use the Flutter SDK only |
| Flutter binding | Outside native macOS and Windows, `DevicePower.start()` attaches a lifecycle observer, so call it from the main isolate once Flutter's binding exists |
| Android manifest | For `NotificationPermission` only: the app declares `POST_NOTIFICATIONS` itself, as [Android Setup](../basics/notification-permission.md#android-setup) shows |

> [!NOTE]
> Beside a package that asks for `dbus` 0.8 (`wakelock_plus` 1.8.1 and later does), version solving fails: `battery_plus` 7.1.2 takes `upower` 0.7, which holds `dbus` below 0.8. Until a newer `battery_plus` lifts it, add `upower: ^0.8.0` under `dependency_overrides` in the app, or keep `wakelock_plus: 1.8.0`. `upower` and `dbus` run on Linux only.

<a name="what-you-do-not-need"></a>
## What You Do Not Need

- No service provider, config file, facade or CLI command. The package depends on `magic` only for `MagicPlatform.isTvOS`, so nothing of the framework needs installing or bootstrapping. Construct the classes where you need them: a controller, a provider's `boot()` or a background job.
- No `plugin:install` step.
- No Runner edit. The package's macOS plugin registers the `magic_device/window` channel itself, so the host's `MainFlutterWindow.swift` stays Flutter's stock one.
- No `MainActivity` or `AppDelegate` edit. The package's Android plugin registers the `magic_device/television` channel itself, the Android and iOS plugins register `magic_device/secure_screen`, and all three plugins register `magic_device/info` and `magic_device/notification_permission`.
- No permission, and none that the package adds to your app. `DeviceInfo.name()` reads only what the platform gives every app. `NotificationPermission` is the one part that asks for one, and on Android it needs the app's own manifest line.

<a name="verify"></a>
## Verify

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_device/magic_device.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final DevicePower power = DevicePower()..start();
  debugPrint('on mains: ${await power.charging}, away: ${power.idle}');
  power.stop();

  debugPrint('fullscreen available: ${WindowFullscreen.instance.available}');
}
```

On a laptop on battery this prints `on mains: false`. `fullscreen available` is `true` on macOS and `false` everywhere else.

<a name="platforms"></a>
## Platforms

| Signal | Source |
|:-------|:-------|
| `DevicePower.charging` | `battery_plus`. A platform with no implementation answers `false`, and a web browser without `navigator.getBattery` reports `unknown`, which also reads as `false`. |
| `DevicePower.charging` on an Android TV | `true` without reading the battery: the package's Android plugin asks `UiModeManager` and the answer is reused once it settles. |
| `DevicePower.charging` on tvOS | `true` without reading the battery or opening a channel: `MagicPlatform.isTvOS` is asked before the platform, because tvOS reports itself as iOS. |
| `DevicePower.idle` on native macOS and Windows | The system-wide last-input clock. |
| `DevicePower.idle` everywhere else, web included | The app lifecycle: idle whenever the app is not in front. |
| `DeviceInfo.name()` | The package's plugin on Android, iOS and macOS, the host name on Windows and Linux, the user agent on the web, and `Apple TV` on tvOS. |
| `WindowFullscreen` | macOS only. `available` is `false` elsewhere and `toggle()` sends nothing. |
| `SecureScreen` | Android (`FLAG_SECURE`) and iOS (the launch screen as a cover while the app is not active). Everywhere else it only builds its child. |
| `NotificationPermission` | Android, iOS and macOS. Everywhere else, web included, it answers that nothing is blocked. |

<a name="related-documentation"></a>
## Related Documentation

- [DevicePower](../basics/device-power.md): mains power and viewer idle.
- [DeviceInfo](../basics/device-info.md): a name for the device.
- [WindowFullscreen](../basics/window-fullscreen.md): the macOS window state and its toggle.
- [SecureScreen](../basics/secure-screen.md): keeping a sensitive screen out of the app switcher.
- [NotificationPermission](../basics/notification-permission.md): reading and asking for the notification permission.
- [Testing](../guides/testing.md): injecting every platform read.
