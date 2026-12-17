import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_device/src/power/android_television.dart';
import 'package:magic_device/src/television.dart';

const MethodChannel _channel = MethodChannel('magic_device/television');

/// Stands in for the Android plugin: answers [television] and counts the
/// calls, or answers nothing at all when [television] is null.
void _answer(bool? television, List<String> calls) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        _channel,
        television == null
            ? null
            : (MethodCall call) async {
                calls.add(call.method);
                return television;
              },
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<String> calls = [];

  setUp(() {
    calls.clear();
    resetAndroidTelevision();
  });

  tearDown(() {
    _answer(null, calls);
    resetAndroidTelevision();
    MagicPlatform.debugTvOSOverride = null;
    debugDefaultTargetPlatformOverride = null;
  });

  test('an Android television says so through the channel', () async {
    _answer(true, calls);

    expect(await isTelevision(platform: TargetPlatform.android), isTrue);
    expect(calls, ['isTelevision']);
  });

  test('any other Android device does not', () async {
    _answer(false, calls);

    expect(await isTelevision(platform: TargetPlatform.android), isFalse);
  });

  test('an Android without the native half is not a television', () async {
    expect(await isTelevision(platform: TargetPlatform.android), isFalse);
  });

  test('an Apple TV is a television without any native call', () async {
    _answer(true, calls);
    MagicPlatform.debugTvOSOverride = true;

    expect(await isTelevision(platform: TargetPlatform.iOS), isTrue);
    expect(calls, isEmpty);
  });

  for (final TargetPlatform platform in const [
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.linux,
    TargetPlatform.windows,
    TargetPlatform.fuchsia,
  ]) {
    test('${platform.name} is not a television and never asks', () async {
      _answer(true, calls);

      expect(await isTelevision(platform: platform), isFalse);
      expect(calls, isEmpty);
    });
  }

  test('the platform defaults to the running one', () async {
    _answer(true, calls);
    MagicPlatform.debugTvOSOverride = false;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    expect(await isTelevision(), isFalse);
    expect(calls, isEmpty);
  });
}
