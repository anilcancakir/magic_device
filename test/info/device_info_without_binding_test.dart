import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/src/info/device_info.dart';

/// No `TestWidgetsFlutterBinding` is created in this file, which is the state
/// of a plain `test()` that names the device and never touches one.
void main() {
  test('answers the fallback instead of throwing', () async {
    expect(await DeviceInfo.name(platform: TargetPlatform.android), 'Android');
  });
}
