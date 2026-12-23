import 'dart:io';

/// The computer's name on its network, as the system reports it, or blank when
/// the system refuses to say. A test passes its own [hostName].
String readSystemName({String Function() hostName = _hostName}) {
  try {
    return hostName();
  } on OSError {
    return '';
  }
}

String _hostName() => Platform.localHostname;
