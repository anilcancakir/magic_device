---
name: magic-device
description: "Gate background work on mains power and viewer idle, drive macOS window fullscreen, and keep a sensitive screen out of the app switcher, with the magic_device package."
version: 1.3.0
when_to_use: "Use when code imports package:magic_device or needs DevicePower, WindowFullscreen, SecureScreen, isTelevision, a charging or away check, a television (Android TV or Apple TV) check, a macOS fullscreen toggle, or a screen hidden from the app switcher or from Android screenshots (FLAG_SECURE)."
---

# magic_device

Two classes and one function answer four device questions. `DevicePower` says whether the device is on mains power and whether the viewer is away, so a heavy background job knows when it is safe to run. `isTelevision()` says whether the device is an Android TV or an Apple TV. `WindowFullscreen` says whether the macOS window is fullscreen and flips it. A widget, `SecureScreen`, keeps a sensitive screen out of the app switcher. There is no service provider, config file, facade or CLI command. The package depends on `magic` only for `MagicPlatform.isTvOS`: construct the classes where you need them (a controller, a provider's `boot()`, a background job).

This skill covers `magic_device` only. The Magic framework itself is the `magic-framework` skill; this package needs none of it beyond that one platform check.

## Install

```bash
flutter pub add magic_device
```

Requires Dart >=3.13 and Flutter >=3.47. There is no `plugin:install` step. The macOS plugin registers the `magic_device/window` channel by itself, so the host's `MainFlutterWindow.swift` stays Flutter's stock one; do not edit it. The Android plugin registers `magic_device/television` the same way, so `MainActivity` needs no edit either, and the Android and iOS plugins register `magic_device/secure_screen`. Import only the barrel, because everything under `src/` is private:

```dart
import 'package:magic_device/magic_device.dart';
```

`BatteryState` is re-exported from the barrel, so a custom `batteryState` reader names the type without adding `battery_plus` to the app's own dependencies.

## DevicePower rules

1. Call `start()` before you read `idle`. Nothing is collected until then, `idle` stays false, and `stop()` resets it to false so a stopped instance claims no stale signal. Outside native macOS and Windows `start()` attaches a lifecycle observer, so call it from the main isolate once Flutter's binding exists, not from a background isolate.
2. `charging` is a `Future<bool>` that asks the platform on every read; `idle` is a cached `bool`. Await the first, never await or cache the second.
3. Let one component own `start()` and `stop()`. `DevicePower.instance` is shared and `stop()` has no reference count, so one consumer stopping it closes every other consumer's idle gate.
4. `DevicePower.instance` answers for an Android TV with no setup: on Android the default `television` reader asks the package's Android plugin (`UiModeManager`, channel `magic_device/television`) and reuses a settled answer, tvOS answers true without asking, and every other platform answers false without asking. That default is the public top-level `isTelevision({platform})`; call it for a television check outside `DevicePower`. Do not carry a host-side TV detector or channel; pass `television:` only for another signal or to fix the answer in a test. Under `flutter_test` (Android by default) a plain `test()` reads false, and a `testWidgets` body hangs on the channel unless it passes `television:` or a non-Android `platform:` (`platform: TargetPlatform.android` alone still asks it).
5. To fake or replace the battery read, pass `batteryState:` instead of calling `Battery()` yourself; `DevicePower` already holds it.
6. `BatteryState.unknown` is not mains: it is what a batteryless Android reports. Do not widen the rule; a television answers through `television`. `full`, `charging` and `connectedNotCharging` count (a batteryless Mac reports the last). A platform with no `battery_plus` implementation answers false.
7. State what `idle` means per platform. On native macOS and Windows it is the system-wide last-input clock, read at `start()` and then every `DevicePower.pollInterval` (30 seconds) against `DevicePower.idleThreshold` (2 minutes). Everywhere else, web included, it means the app is not in front (any state but `resumed`, so `inactive` counts), immediately and with no threshold, never "no touches for two minutes".

## WindowFullscreen rules

1. Use `WindowFullscreen.instance` only. There is no public constructor, because the channel takes one handler and a second object would replace the first one's. The first use reads the window once, so a window that opens already fullscreen is picked up.
2. A view adds and removes a listener and never disposes the shared instance, or every other reader is left on a disposed notifier.
3. Gate every control on `available`. It is true on macOS only (never on web); elsewhere `toggle()` sends nothing.
4. Read the right state. `active` is what the window last confirmed, `target` moves on AppKit's will-notification (the did-notification settles it with `active`) so a layout can animate with the window, and `transitioning` covers the gap while the window size changes on every frame.
5. Expect `toggle()` to be ignored while a press or a transition is under way, so a double press cannot undo itself. Catch the `PlatformException` with code `no_window` where a user can trigger it.
6. Treat a `toggle()` that changes nothing as normal, not as an error: AppKit ignores the call for an app that is not frontmost.
7. The state follows the window, not the calls: the green button, Esc and the Window menu notify listeners exactly as `toggle()` does.

## SecureScreen rules

1. Wrap the sensitive screen itself (`SecureScreen(child: OtpView())`), not the app: the protection covers the whole window for as long as that screen shows. There is no imperative on or off, and nothing to configure.
2. It is held while the widget is mounted and its `TickerMode` is enabled. A page an opaque route covers lets go and takes it back as that route starts to leave; a page behind a dialog or a sheet stays protected. Overlapping screens share one protection until the last lets go.
3. A screen hidden without a navigator holds the protection until its `TickerMode` is off: wrap it in `TickerMode(enabled: selected)`. `IndexedStack`, `Offstage` and a tab a `PageView` keeps alive leave the ticker mode on. The reverse is a leak: a page still visible under `TickerMode(enabled: false)` is not protected, so pause animations with a `TickerMode` inside the `SecureScreen`.
4. On Android it is `FLAG_SECURE`: blank in the app switcher, no screenshot, no recording. The first frame can be drawn before the window has taken the flag. Do not add your own channel for it. A flag the host set before (in `onCreate`) is never cleared, but one it sets after the plugin did can be, and the flag is counted per Flutter engine, so two engines in one activity can lose it.
5. On iOS the app's launch screen covers the window while the app is not active, so it also shows behind Control Centre and a system prompt. iOS cannot block a screenshot or a recording, and the widget does not react to one that is running: never tell the user it does. The cover does not hide the system keyboard, and an iPad app with several windows is not supported.
6. Everywhere else, web and desktop included, it only builds its child, so no platform check is needed around it.
7. After a hot restart on a secure page the native protection stays on until another `SecureScreen` opens and closes. Debug only, not a bug to fix in the app.

## Recipes

Gate a heavy job on mains power and an away viewer:

```dart
import 'package:magic_device/magic_device.dart';

Future<bool> safeToRunJob() async {
  final DevicePower power = DevicePower();
  power.start();

  try {
    return await power.charging && power.idle;
  } finally {
    power.stop();
  }
}
```

A fullscreen button that follows the window. `ListenableBuilder` adds and removes the listener itself, and the handler catches the one refusal a user can cause:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // PlatformException
import 'package:magic_device/magic_device.dart';

Widget fullscreenButton() {
  if (!WindowFullscreen.instance.available) return const SizedBox.shrink();

  return ListenableBuilder(
    listenable: WindowFullscreen.instance,
    builder: (BuildContext context, Widget? child) => IconButton(
      icon: Icon(
        WindowFullscreen.instance.active
            ? Icons.fullscreen_exit
            : Icons.fullscreen,
      ),
      onPressed: () async {
        try {
          await WindowFullscreen.instance.toggle();
        } on PlatformException catch (error) {
          if (error.code != 'no_window') rethrow;
        }
      },
    ),
  );
}
```

## Testing

No mocking library is needed. Every `DevicePower` platform read is a constructor parameter except the app lifecycle. `idleDuration` returns milliseconds:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

void main() {
  test('a discharging device with an away viewer', () async {
    final DevicePower power = DevicePower(
      batteryState: () async => BatteryState.discharging,
      idleDuration: () async => const Duration(minutes: 5).inMilliseconds,
      platform: TargetPlatform.macOS,
    );

    power.start();
    await power.refreshIdle(); // @visibleForTesting: drive the poll without waiting

    expect(await power.charging, isFalse);
    expect(power.idle, isTrue);

    power.stop();
  });
}
```

A host that calls `isTelevision()` itself meets the same Android channel, and `flutter_test` runs as Android by default, so a `testWidgets` body that calls it bare hangs. Pass `platform:` or set `debugDefaultTargetPlatformOverride` to a non-Android platform for `false` without asking, or set `MagicPlatform.debugTvOSOverride = true` for `true` (back to `null` in `tearDown`); a `testWidgets` body must use one of them. A plain `test()` that reads the Android answer with no handler settles `false` for the isolate and nothing public resets it, so keep a test that needs the Android branch in its own file.

For the lifecycle path (any platform but native macOS and Windows), call `TestWidgetsFlutterBinding.ensureInitialized()` and then `binding.handleAppLifecycleStateChanged(AppLifecycleState.paused)`.

For `WindowFullscreen`, set `debugDefaultTargetPlatformOverride = TargetPlatform.macOS` in `setUp` and stand a fake window on the `magic_device/window` channel through `TestDefaultBinaryMessengerBinding`, because the first use of `instance` on macOS reads the window over that channel. In `tearDown` call `WindowFullscreen.resetInstance()` first, then clear the mock handler, then set the override back to null; the other order leaves the channel handler installed. Inside `testWidgets` end the body with `resetInstance()` and `debugDefaultTargetPlatformOverride = null` instead, because the binding checks the override before `tearDown` runs.

A view wrapped in `SecureScreen` needs nothing in a widget test: without the plugin it stays quiet. To assert the protection, record `setSecure` (a `bool`) on the `magic_device/secure_screen` channel, which is open under `flutter_test`'s default platform, and call `SecureScreen.resetProtection()` in `tearDown`. `true` is sent as the screen is built; `false` goes out a frame after it is gone, so `pump()` once more before expecting it.
