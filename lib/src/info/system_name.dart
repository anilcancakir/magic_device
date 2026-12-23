/// The name read without a plugin, kept behind a conditional export so
/// `dart:io` never runs on the web and `dart:js_interop` never reaches a native
/// build.
library;

export 'system_name_io.dart'
    if (dart.library.js_interop) 'system_name_web.dart';
