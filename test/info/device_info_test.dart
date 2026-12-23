import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_device/src/info/device_info.dart';

const MethodChannel _channel = MethodChannel('magic_device/info');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<String> calls = [];

  /// Stands in for the native half: answers [device] and counts the calls.
  void answer(Map<String, String?>? device) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (MethodCall call) async {
          calls.add(call.method);
          return device;
        });
  }

  setUp(calls.clear);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
    DeviceInfo.debugNameOverride = null;
    MagicPlatform.debugTvOSOverride = null;
    debugDefaultTargetPlatformOverride = null;
  });

  group('with a native half', () {
    const Map<TargetPlatform, String> fallbacks = {
      TargetPlatform.android: 'Android',
      TargetPlatform.iOS: 'iOS',
      TargetPlatform.macOS: 'Mac',
    };

    for (final MapEntry(key: platform, value: fallback) in fallbacks.entries) {
      test('${platform.name} answers the name the system holds', () async {
        answer({'name': ' Living room ', 'model': 'Model 1'});

        expect(await DeviceInfo.name(platform: platform), 'Living room');
        expect(calls, ['describe']);
      });

      test('${platform.name} answers "$fallback" for a blank name', () async {
        answer({'name': '  ', 'manufacturer': '', 'model': null});

        expect(await DeviceInfo.name(platform: platform), fallback);
      });

      test('${platform.name} answers "$fallback" without the plugin', () async {
        expect(await DeviceInfo.name(platform: platform), fallback);
      });

      test('${platform.name} answers "$fallback" for a failed read', () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              _channel,
              (MethodCall call) async =>
                  throw PlatformException(code: 'unavailable'),
            );

        expect(await DeviceInfo.name(platform: platform), fallback);
      });
    }

    test('a renamed device answers its new name', () async {
      answer({'name': 'Before'});
      expect(await DeviceInfo.name(platform: TargetPlatform.android), 'Before');

      answer({'name': 'After'});
      expect(await DeviceInfo.name(platform: TargetPlatform.android), 'After');
    });
  });

  group('an Android without a name', () {
    const List<(String?, String?, String)> devices = [
      ('Google', 'Pixel 9', 'Google Pixel 9'),
      ('HTC', 'HTC One', 'HTC One'),
      ('OnePlus', 'ONEPLUS A6003', 'ONEPLUS A6003'),
      (null, 'Pixel 9', 'Pixel 9'),
      ('unknown', 'Pixel 9', 'Pixel 9'),
      ('Google', null, 'Google'),
      ('Google', 'unknown', 'Google'),
      ('unknown', 'unknown', 'Android'),
    ];

    for (final (String? manufacturer, String? model, String name) in devices) {
      test('$manufacturer and $model answer "$name"', () async {
        answer({'name': null, 'manufacturer': manufacturer, 'model': model});

        expect(await DeviceInfo.name(platform: TargetPlatform.android), name);
      });
    }
  });

  test('an Apple TV answers its product name without asking', () async {
    answer({'name': 'Living room'});
    MagicPlatform.debugTvOSOverride = true;

    expect(await DeviceInfo.name(platform: TargetPlatform.iOS), 'Apple TV');
    expect(calls, isEmpty);
  });

  group('a desktop without a native half', () {
    for (final TargetPlatform platform in const [
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      test('${platform.name} answers the computer name', () async {
        answer({'name': 'Living room'});

        expect(
          await DeviceInfo.name(platform: platform),
          DeviceInfo.computerName(Platform.localHostname, platform),
        );
        expect(calls, isEmpty);
      });
    }

    test('a computer name is trimmed', () {
      expect(
        DeviceInfo.computerName(' DESKTOP-1 ', TargetPlatform.windows),
        'DESKTOP-1',
      );
    });

    for (final String unnamed in const [
      '',
      ' ',
      'localhost',
      'localhost.localdomain',
    ]) {
      test('"$unnamed" is not a name', () {
        expect(
          DeviceInfo.computerName(unnamed, TargetPlatform.windows),
          'Windows',
        );
        expect(DeviceInfo.computerName(unnamed, TargetPlatform.linux), 'Linux');
      });
    }
  });

  test('the platform defaults to the running one', () async {
    answer({'name': 'Living room'});
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;

    expect(await DeviceInfo.name(), 'Living room');
  });

  testWidgets('the override answers without asking', (
    WidgetTester tester,
  ) async {
    answer({'name': 'Living room'});
    DeviceInfo.debugNameOverride = 'Bedroom TV';

    expect(await DeviceInfo.name(), 'Bedroom TV');
    expect(calls, isEmpty);
  });
}
