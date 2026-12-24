# Testing

Test code that depends on `DevicePower`, `isTelevision()`, `DeviceInfo`, `WindowFullscreen`, `SecureScreen` and `NotificationPermission` without a device, a plugin or a mocking library.

- [DevicePower](#devicepower)
- [isTelevision](#istelevision)
- [DeviceInfo](#deviceinfo)
- [Lifecycle](#lifecycle)
- [WindowFullscreen](#windowfullscreen)
- [SecureScreen](#securescreen)
- [NotificationPermission](#notificationpermission)
- [Related Documentation](#related-documentation)

<a name="devicepower"></a>
## DevicePower

Every platform read is a constructor parameter, so a test needs no plugin. `idleDuration` returns milliseconds.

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

`BatteryState` comes from `package:magic_device/magic_device.dart`, so the test does not need `battery_plus` as a direct dependency.

`flutter_test` runs as Android by default, and on Android the default `television` reader asks the `magic_device/television` channel. In a plain `test()`, with no binding or with a binding and no handler, nothing answers it and it reads `false`. In a `testWidgets` body the platform reply never arrives (the `FakeAsync` zone swallows it) and `charging` would wait for ever, so pass `television:` with the answer the test needs, or a non-Android `platform:`; `platform: TargetPlatform.android` alone still asks the channel. A settled answer is reused by later tests in the same isolate, even after a mock handler is removed, so a test that needs its own answer passes `television:`.

<a name="istelevision"></a>
## isTelevision

A host that calls `isTelevision()` itself meets the same Android channel: `flutter_test` runs as Android by default, so a `testWidgets` body that calls it bare waits for ever on a reply the `FakeAsync` zone swallows. Every test that reaches it picks one of these seams:

| Seam | `isTelevision()` answers |
|:-----|:-------------------------|
| `platform: TargetPlatform.iOS` (any non-Android platform) | `false`, without asking the channel |
| `debugDefaultTargetPlatformOverride = TargetPlatform.iOS` (any non-Android platform) | `false`, without asking the channel |
| `MagicPlatform.debugTvOSOverride = true` | `true`, without asking the channel |

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

void main() {
  testWidgets('a phone is not a television', (WidgetTester tester) async {
    expect(await isTelevision(platform: TargetPlatform.iOS), isFalse);
  });
}
```

An earlier plain `test()` that reads the Android answer with no handler settles `false` for the isolate, and nothing public resets it, so a test that needs the Android branch to answer `true` belongs in its own test file. Set `MagicPlatform.debugTvOSOverride` back to `null` in `tearDown`. `debugDefaultTargetPlatformOverride` is cleared at the end of a `testWidgets` body, as under [WindowFullscreen](#windowfullscreen).

<a name="deviceinfo"></a>
## DeviceInfo

Set `DeviceInfo.debugNameOverride` to the name the test needs. It answers on every platform without asking the channel, so it works in a `testWidgets` body too, where a bare `DeviceInfo.name()` waits for ever on a reply the `FakeAsync` zone swallows.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

void main() {
  tearDown(() => DeviceInfo.debugNameOverride = null);

  testWidgets('the hand-off names the television', (WidgetTester tester) async {
    DeviceInfo.debugNameOverride = 'Living room TV';

    expect(await DeviceInfo.name(), 'Living room TV');
  });
}
```

A plain `test()` needs either that override or a binding: without both, `name()` fails with Flutter's own "Binding has not yet been initialized" error on Android (`flutter_test`'s default platform), iOS and macOS. After `TestWidgetsFlutterBinding.ensureInitialized()`, with nothing behind the channel, the answer is the fallback, `Android` by default.

<a name="lifecycle"></a>
## Lifecycle

The app lifecycle is the one read that cannot be injected. On every platform but native macOS and Windows, drive it through the test binding:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

void main() {
  final TestWidgetsFlutterBinding binding =
      TestWidgetsFlutterBinding.ensureInitialized();

  test('idle follows the app lifecycle', () {
    final DevicePower power = DevicePower(platform: TargetPlatform.android)
      ..start();

    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(power.idle, isTrue);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(power.idle, isFalse);

    power.stop();
  });
}
```

<a name="windowfullscreen"></a>
## WindowFullscreen

On macOS the first use of `WindowFullscreen.instance` asks the window for its state over the `magic_device/window` channel, so any test that reaches it under a macOS override needs a fake window on that channel. Set the override and the fake in `setUp`, and undo both in `tearDown` in this order:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

const MethodChannel channel = MethodChannel('magic_device/window');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'isFullScreen') return false;
      return null; // toggleFullScreen
    });
  });

  tearDown(() {
    WindowFullscreen.resetInstance();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('the will-notification moves target ahead of active', () async {
    final WindowFullscreen window = WindowFullscreen.instance;
    await Future<void>.delayed(Duration.zero); // let the first read settle

    // Deliver the notification the plugin would post.
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('willEnterFullScreen'),
      ),
      (ByteData? _) {},
    );

    expect(
      (window.active, window.target, window.transitioning),
      (false, true, true),
    );
  });
}
```

Reset the instance first, then clear the mock handler, then the override. Resetting the override first leaves the channel handler installed, because the reader only clears its handler while `available` is true.

That `tearDown` order is for plain `test()`. Inside `testWidgets` the binding checks that every foundation debug variable is unset at the end of the test body, before `tearDown` runs, so with the override set in `setUp` end the body with `WindowFullscreen.resetInstance();` and `debugDefaultTargetPlatformOverride = null;`. If you use `variant: TargetPlatformVariant.only(TargetPlatform.macOS)` instead, leave the override out of `setUp` (the variant sets it and clears it before `tearDown`) and still end the body with `WindowFullscreen.resetInstance();`, so the reader drops its channel handler while the platform is macOS.

The four notifications the plugin posts are `willEnterFullScreen`, `didEnterFullScreen`, `willExitFullScreen` and `didExitFullScreen`.

<a name="securescreen"></a>
## SecureScreen

A view wrapped in `SecureScreen` needs nothing in a widget test: with no plugin behind the channel the widget stays quiet and builds its child. To check that a screen is protected, record what it sends on `magic_device/secure_screen`, a `setSecure` call with a `bool`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

const MethodChannel channel = MethodChannel('magic_device/secure_screen');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<Object?> sent = [];

  setUp(() {
    sent.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      sent.add(call.arguments);
      return null;
    });
  });

  tearDown(() {
    SecureScreen.resetProtection();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('the code screen is protected', (WidgetTester tester) async {
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    expect(sent, [true]);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(); // off goes out a frame after the screen is gone
    expect(sent, [true, false]);
  });
}
```

`flutter_test` runs as Android by default, so the channel is open without a platform override. `resetProtection()` forgets every holder and sends nothing, so one test's screen never counts in the next.

<a name="notificationpermission"></a>
## NotificationPermission

Set `NotificationPermission.debugStatusOverride`. It fixes `status()`, `blocked()` and `allow()` on every platform without the channel, where a bare call waits for ever in a `testWidgets` body. `allow()` shows nothing and answers whether the override is `allowed`, so set what the person chooses before the tap:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/magic_device.dart';

void main() {
  tearDown(() => NotificationPermission.debugStatusOverride = null);

  testWidgets('the tap turns notifications on', (WidgetTester tester) async {
    NotificationPermission.debugStatusOverride =
        NotificationPermissionStatus.askable;
    expect(await NotificationPermission.blocked(), isTrue);

    bool? allowed;
    await tester.pumpWidget(
      GestureDetector(
        onTap: () async => allowed = await NotificationPermission.allow(),
        child: const Text('Turn on', textDirection: TextDirection.ltr),
      ),
    );

    NotificationPermission.debugStatusOverride =
        NotificationPermissionStatus.allowed;
    await tester.tap(find.text('Turn on'));
    await tester.pump();

    expect(allowed, isTrue);
  });
}
```

<a name="related-documentation"></a>
## Related Documentation

- [DevicePower](../basics/device-power.md): the signals the readers replace.
- [DeviceInfo](../basics/device-info.md): what each platform answers.
- [WindowFullscreen](../basics/window-fullscreen.md): the state the notifications drive.
- [SecureScreen](../basics/secure-screen.md): when the protection is held.
- [NotificationPermission](../basics/notification-permission.md): what each status means.
