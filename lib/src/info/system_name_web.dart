import 'dart:js_interop';

import 'package:magic_device/src/info/browser_name.dart';

@JS('navigator.userAgent')
external String get _userAgent;

/// The browser and its system: a page is never told the device's own name.
String readSystemName() => browserName(_userAgent);
