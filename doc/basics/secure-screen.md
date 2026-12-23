# SecureScreen

Keep a sensitive screen, such as a one-time code or a payment detail, out of the system app switcher, and on Android out of screenshots too.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [What Each Platform Hides](#what-each-platform-hides)
- [When the Protection Is Held](#when-the-protection-is-held)
- [Errors](#errors)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

Wrap the screen. There is nothing to configure, start or stop.

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_device/magic_device.dart';

class CodePage extends StatelessWidget {
  const CodePage({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return SecureScreen(child: Center(child: Text(code)));
  }
}
```

<a name="quick-reference"></a>
## Quick Reference

| Member | Type | Meaning |
|:-------|:-----|:--------|
| `SecureScreen({required child})` | `Widget` | Builds `child`, and protects the window while it is the screen showing. |
| `resetProtection()` | `static void` | Test-only: forgets every holder and sends nothing. |

<a name="what-each-platform-hides"></a>
## What Each Platform Hides

| Platform | App switcher | Screenshots and recordings |
|:---------|:-------------|:---------------------------|
| Android | Blank (`FLAG_SECURE` on the activity's window) | Blocked by the same flag |
| iOS 15.0 or later | The app's launch screen covers the window | **Not blocked**: iOS gives an app no way to refuse one |
| Web, macOS, Windows, Linux | Nothing changes | Nothing changes |

On iOS the cover goes up when the app stops being active and comes down when it is active again. It is the storyboard `UILaunchStoryboardName` names in `Info.plist`, or a plain view in the system background colour when the app has none. Three things are outside its reach:

- A capture that is already running. The widget does not react to a screen recording or to mirroring, and the screen is in it.
- The system keyboard. It has a window of its own, above the one that is covered, so an open keyboard can still show.
- An app with several windows, such as an iPad app that opts in to multiple scenes. The cover follows the app as a whole, not each window, so this is not supported: one window can go to the background uncovered while another stays active.

On Android the flag is put back when a configuration change recreates the activity. A flag the host set on its own window before is left alone, so an app that secures everything from the start stays secured.

<a name="when-the-protection-is-held"></a>
## When the Protection Is Held

The protection belongs to the whole window. It is held while the widget is mounted and its `TickerMode` is enabled, which a `Navigator` turns off for a page that an opaque route covers.

| Situation | Protection |
|:----------|:-----------|
| The screen is showing | On |
| A dialog or a sheet is open over it | On |
| A full page is pushed over it | On until just after the transition ends, then off |
| That page is popped | On again as the pop starts |
| One secure screen replaces another, or two overlap | On throughout; off once the last lets go |
| The screen is removed | Off one frame later |

Turning it on is asked for while the screen is being built, and the child is not held back for the answer. Android applies the flag at a later pass over the window, so the first frame of the screen can be drawn before the protection is on.

Turning it off waits until the frame without the screen has been drawn and one more has followed, so the last frame that shows the secret is still protected. A secure screen that arrives in between keeps the protection on, without a flicker.

<a name="errors"></a>
## Errors

The widget never throws and always builds its child. A missing plugin (a widget test, or a host that stripped the native half) is ignored. Any other `PlatformException` goes to `FlutterError.reportError`, so it reaches `FlutterError.onError` and the crash reporter behind it.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Promising users that a screenshot or a recording is impossible | True on Android only. On iOS the widget hides the app switcher preview and nothing else. |
| Wrapping the whole app | Every screen then loses screenshots on Android. Wrap the sensitive screen only. |
| Hiding a secure tab with `IndexedStack` or `Offstage`, or keeping it alive in a `PageView` | Its `TickerMode` stays enabled, so the protection stays on while another tab shows. Wrap each tab in `TickerMode(enabled: selected, child: ...)`. |
| Showing a secure screen under `TickerMode(enabled: false)`, for example to pause its animations | It is visible but not protected, because the ticker mode is what says whether a screen shows. Put the `TickerMode` inside the `SecureScreen`. |
| Running two Flutter engines in one activity, or setting `FLAG_SECURE` from the host while a secure screen shows | The flag is counted per engine, and the plugin clears a flag it added. The other engine, or the host, can lose the flag it still wants. Set the host's flag before the engine attaches, in `onCreate`. |
| Finding the protection still on after a hot restart on a secure page | Debug only: the native half outlives the Dart one that forgot it. Open and close a `SecureScreen` to turn it off. |
| Reading the launch screen behind Control Centre or a system prompt as a bug | On iOS those make the app inactive, and the cover is up until it is active again. |
| Expecting a native dialog or another activity to be protected | Each has its own window. The widget protects the one that holds the Flutter view. |
| Adding a `FLAG_SECURE` channel to `MainActivity` | Not needed: the package's Android plugin finds the activity itself. |

<a name="related-documentation"></a>
## Related Documentation

- [Installation](../getting-started/installation.md): requirements and platform support.
- [WindowFullscreen](./window-fullscreen.md): the macOS window state.
- [Testing](../guides/testing.md#securescreen): asserting that a screen is protected.
