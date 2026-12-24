/// # Magic Device, device signals for Flutter
library;

// `DevicePower`'s constructor takes a battery reader returning this type, so a
// host that supplies its own reader should not need `battery_plus` as a direct
// dependency just to name it.
export 'package:battery_plus/battery_plus.dart' show BatteryState;

export 'src/info/device_info.dart';
export 'src/notifications/notification_permission.dart';
export 'src/notifications/notification_permission_status.dart';
export 'src/power/device_power.dart';
export 'src/secure/secure_screen.dart';
export 'src/television.dart';
export 'src/window/window_fullscreen.dart';
