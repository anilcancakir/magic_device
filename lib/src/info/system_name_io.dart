import 'dart:io';

/// The computer's name on its network, as the system reports it.
String readSystemName() => Platform.localHostname;
