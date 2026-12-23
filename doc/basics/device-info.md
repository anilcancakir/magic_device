# DeviceInfo

Read a name a person recognises the device by, without a permission, for a list of their devices or a hand-off from one to another.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [What Each Platform Answers](#what-each-platform-answers)
- [When There Is No Name](#when-there-is-no-name)
- [Privacy](#privacy)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

```dart
import 'package:magic_device/magic_device.dart';

Future<String> handOffPrompt() async =>
    'Fill in the form on ${await DeviceInfo.name()}';
```

<a name="quick-reference"></a>
## Quick Reference

| Member | Type | Meaning |
|:-------|:-----|:--------|
| `DeviceInfo.name({platform})` | `static Future<String>` | The device's name. Never empty and never throws for a platform that cannot answer. Read again on every call, because the owner can rename the device. `platform` defaults to `defaultTargetPlatform`. |
| `DeviceInfo.debugNameOverride` | `static String?` | Test-only: replaces the answer of `name()` on every platform. `null` reads the device. |

<a name="what-each-platform-answers"></a>
## What Each Platform Answers

| Platform | Answer |
|:---------|:-------|
| Android and Android TV | The name in the system settings (`Settings.Global.DEVICE_NAME`, Android 7.1 or later). Without one, the manufacturer and model as the maker writes them (`Google Pixel 9`); a model that already opens with the manufacturer is not given it twice (`HTC One`). |
| iOS | `UIDevice.current.name`. From iOS 16 that is the generic model (`iPhone`), unless the app holds Apple's `com.apple.developer.device-information.user-assigned-device-name` entitlement, which Apple grants on request. Before iOS 16 it is the name the owner gave. |
| tvOS | `Apple TV`, without opening a channel: the package has no tvOS plugin to read the name with. |
| macOS | The computer name in the system settings (`Host.current().localizedName`). |
| Windows and Linux | The host name (`Platform.localHostname`), without a plugin. |
| Web | The browser with its system, from the user agent: `Chrome (macOS)`. A page is never told the device's own name. |

On the web an unknown browser reads `Browser (Windows)`, an unknown system is left out (`Firefox`), and with neither known the answer is `Browser`. An iPad asks for desktop pages by default and calls itself a Mac, so it reads `Safari (macOS)`. A browser whose user agent carries only Chrome's or Safari's tokens is named `Chrome` or `Safari`, and a page inside an Android webview is named `Chrome`.

<a name="when-there-is-no-name"></a>
## When There Is No Name

A blank name, a host that stripped the plugin, a failed read or a computer still called `localhost` answers the platform's own name: `Android`, `iOS`, `Mac`, `Windows` or `Linux`. The answer is not translated, and it does not say that it is a fallback.

<a name="privacy"></a>
## Privacy

The name is personal data: people name a device after themselves (`Anna's iPhone`), and a computer name often holds a full name. The package neither logs nor stores it. In your app:

- Never log it, and keep it out of analytics and crash reports.
- Send it only when a feature needs it, such as the hand-off itself or a list of signed-in devices, and only to the account it belongs to.
- Treat a name that arrives from another device as untrusted text: its owner typed it, so bound its length before you store or show it.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Calling it before Flutter's binding exists | On Android, iOS and macOS it fails with Flutter's own binding error. Call `WidgetsFlutterBinding.ensureInitialized()` first, as in any `main()` that awaits before `runApp()`. |
| Using the name as an identifier | Two devices can share one, and iOS answers `iPhone` for most phones. Keep your own id beside it. |
| Expecting `Anna's iPhone` on iOS 16 or later | Without the entitlement iOS answers the generic model. Tell two apart by something else, such as when each last signed in. |
| Checking the answer for an empty string | It is never empty. |
| Awaiting it in a `testWidgets` body on Android, iOS or macOS | The platform reply never arrives there. Set `DeviceInfo.debugNameOverride`, see [Testing](../guides/testing.md#deviceinfo). |

<a name="related-documentation"></a>
## Related Documentation

- [Installation](../getting-started/installation.md): requirements and platform support.
- [DevicePower](./device-power.md#televisions): whether the device is a television.
- [Testing](../guides/testing.md#deviceinfo): fixing the name in a test.
