import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/src/info/system_name_io.dart';

void main() {
  test('answers the host name', () {
    expect(readSystemName(), Platform.localHostname);
  });

  test('a system that cannot say answers blank', () {
    expect(
      readSystemName(hostName: () => throw const OSError('refused', 1)),
      isEmpty,
    );
  });
}
