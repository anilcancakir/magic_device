# magic_device example

A macOS app with one button that toggles the window's fullscreen through `WindowFullscreen`, and a numbered log of every change the window reports. The Runner is Flutter's stock one: the package's plugin registers the window channel on its own.

```bash
flutter run -d macos
```

Press the button, then the window's green button: each change logs its will-notification before its did-notification.

"Open a secure page" shows a page wrapped in `SecureScreen`. macOS has nothing to protect it with, so to see the effect run `flutter create --platforms=android,ios .` here, start the app on a phone and open the app switcher on that page.

"Allow notifications" calls `NotificationPermission.allow()` and logs the answer. On Android, add the `POST_NOTIFICATIONS` line to the created `AndroidManifest.xml` first.
