import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart' show MagicPlatform;
import 'package:magic_device/src/notifications/notification_permission.dart';
import 'package:magic_device/src/notifications/notification_permission_status.dart';

const MethodChannel _channel = MethodChannel(
  'magic_device/notification_permission',
);

const TargetPlatformVariant _nativeHalves = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> asked;

  /// The state the fake system holds.
  late String system;

  void answerWith(Future<Object?>? Function(MethodCall call)? handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, handler);
  }

  /// A system whose dialog is answered with [dialog], and whose settings page
  /// opens or not.
  void stand({
    required String state,
    FutureOr<String> Function()? dialog,
    bool opens = true,
  }) {
    system = state;
    answerWith((MethodCall call) async {
      asked.add(call.method);

      return switch (call.method) {
        'status' => system,
        'request' => system = await dialog!(),
        'openSettings' => opens,
        _ => throw MissingPluginException(call.method),
      };
    });
  }

  void leaveApp(WidgetTester tester) =>
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);

  void comeBack(WidgetTester tester) =>
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

  setUp(() => asked = []);

  tearDown(() {
    NotificationPermission.debugStatusOverride = null;
    MagicPlatform.debugTvOSOverride = null;
    answerWith(null);
  });

  group('status and blocked', () {
    for (final (
          String answer,
          NotificationPermissionStatus status,
          bool blocked,
        )
        in [
          ('allowed', NotificationPermissionStatus.allowed, false),
          ('askable', NotificationPermissionStatus.askable, true),
          ('refused', NotificationPermissionStatus.refused, true),
        ]) {
      testWidgets('$answer reads as $status', (WidgetTester tester) async {
        stand(state: answer);

        expect(await NotificationPermission.status(), status);
        expect(await NotificationPermission.blocked(), blocked);
        expect(asked, ['status', 'status']);
      }, variant: _nativeHalves);
    }

    testWidgets('is read again on every call', (WidgetTester tester) async {
      stand(state: 'refused');
      expect(await NotificationPermission.blocked(), isTrue);

      system = 'allowed';
      expect(await NotificationPermission.blocked(), isFalse);
    });
  });

  group('allow', () {
    testWidgets('allowed already asks nothing', (WidgetTester tester) async {
      stand(state: 'allowed');

      expect(await NotificationPermission.allow(), isTrue);
      expect(asked, ['status']);
    });

    testWidgets('asks once and answers a yes', (WidgetTester tester) async {
      stand(state: 'askable', dialog: () => 'allowed');

      expect(await NotificationPermission.allow(), isTrue);
      expect(asked, ['status', 'request']);
    }, variant: _nativeHalves);

    for (final String after in ['askable', 'refused']) {
      testWidgets('a no that leaves it $after opens no settings', (
        WidgetTester tester,
      ) async {
        stand(state: 'askable', dialog: () => after);

        expect(await NotificationPermission.allow(), isFalse);
        expect(asked, ['status', 'request']);
      });
    }

    testWidgets('two calls together share one dialog', (
      WidgetTester tester,
    ) async {
      final Completer<String> dialog = Completer<String>();
      stand(state: 'askable', dialog: () => dialog.future);

      final Future<List<bool>> answers = Future.wait([
        NotificationPermission.allow(),
        NotificationPermission.allow(),
      ]);
      await tester.pump();
      dialog.complete('allowed');

      expect(await answers, [true, true]);
      expect(asked, ['status', 'request']);
    });

    testWidgets('a later call asks again', (WidgetTester tester) async {
      stand(state: 'askable', dialog: () => 'askable');

      await NotificationPermission.allow();
      await NotificationPermission.allow();

      expect(asked, ['status', 'request', 'status', 'request']);
    });
  });

  group('allow, refused for good', () {
    /// Calls allow() and collects its answer, which waits for the lifecycle.
    Future<List<bool>> callAllow(WidgetTester tester) async {
      final List<bool> answers = [];
      unawaited(NotificationPermission.allow().then(answers.add));
      await tester.pump();

      return answers;
    }

    for (final (String chosen, bool answer) in [
      ('allowed', true),
      ('refused', false),
    ]) {
      testWidgets('answers $chosen, read once the app is back', (
        WidgetTester tester,
      ) async {
        stand(state: 'refused');
        final List<bool> answers = await callAllow(tester);
        expect(asked, ['status', 'openSettings']);

        leaveApp(tester);
        await tester.pump(NotificationPermission.settingsTimeout * 10);
        expect(answers, isEmpty, reason: 'the person is still in the settings');

        system = chosen;
        comeBack(tester);
        await tester.pump();

        expect(answers, [answer]);
        expect(asked, ['status', 'openSettings', 'status']);
      }, variant: _nativeHalves);
    }

    testWidgets('sees an app that left before the settings call answered', (
      WidgetTester tester,
    ) async {
      final Completer<bool> opened = Completer<bool>();
      system = 'refused';
      answerWith(
        (MethodCall call) async =>
            call.method == 'openSettings' ? opened.future : system,
      );
      final List<bool> answers = await callAllow(tester);

      leaveApp(tester);
      opened.complete(true);
      await tester.pump(NotificationPermission.settingsTimeout * 10);
      expect(answers, isEmpty);

      system = 'allowed';
      comeBack(tester);
      await tester.pump();
      expect(answers, [true]);
    });

    testWidgets('an app the settings never cover reads the state anyway', (
      WidgetTester tester,
    ) async {
      stand(state: 'refused');
      final List<bool> answers = await callAllow(tester);

      await tester.pump(NotificationPermission.settingsTimeout);
      await tester.pump();

      expect(answers, [false]);
      expect(asked, ['status', 'openSettings', 'status']);
    });

    testWidgets('an app that is inactive already, and stays so, waits no '
        'longer', (WidgetTester tester) async {
      leaveApp(tester);
      addTearDown(() => comeBack(tester));
      stand(state: 'refused');
      final List<bool> answers = await callAllow(tester);

      await tester.pump(NotificationPermission.settingsTimeout);
      await tester.pump();

      expect(answers, [false]);
    });

    testWidgets('turning active before the settings open is no return', (
      WidgetTester tester,
    ) async {
      leaveApp(tester);
      stand(state: 'refused');
      final List<bool> answers = await callAllow(tester);

      comeBack(tester);
      await tester.pump();
      expect(answers, isEmpty);

      leaveApp(tester);
      await tester.pump(NotificationPermission.settingsTimeout * 10);
      expect(answers, isEmpty);

      system = 'allowed';
      comeBack(tester);
      await tester.pump();
      expect(answers, [true]);
    });

    testWidgets('settings that do not open answer false at once', (
      WidgetTester tester,
    ) async {
      stand(state: 'refused', opens: false);

      expect(await NotificationPermission.allow(), isFalse);
      expect(asked, ['status', 'openSettings']);
    });
  });

  group('without the permission', () {
    Future<void> expectPlainAnswers() async {
      stand(state: 'refused');

      expect(
        await NotificationPermission.status(),
        NotificationPermissionStatus.allowed,
      );
      expect(await NotificationPermission.blocked(), isFalse);
      expect(await NotificationPermission.allow(), isTrue);
      expect(asked, isEmpty);
    }

    testWidgets(
      'a platform with no such permission never opens the channel',
      (WidgetTester tester) => expectPlainAnswers(),
      variant: const TargetPlatformVariant({
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.fuchsia,
      }),
    );

    testWidgets('neither does tvOS, which reports itself as iOS', (
      WidgetTester tester,
    ) async {
      MagicPlatform.debugTvOSOverride = true;

      await expectPlainAnswers();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('errors', () {
    testWidgets('a permission missing from the manifest is reported, and off', (
      WidgetTester tester,
    ) async {
      answerWith((MethodCall call) async {
        asked.add(call.method);
        if (call.method == 'openSettings') return false;

        throw PlatformException(
          code: 'permission_not_declared',
          message: 'Declare android.permission.POST_NOTIFICATIONS.',
        );
      });
      final Matcher undeclared = isA<PlatformException>().having(
        (PlatformException error) => error.code,
        'code',
        'permission_not_declared',
      );

      expect(
        await NotificationPermission.status(),
        NotificationPermissionStatus.refused,
      );
      expect(tester.takeException(), undeclared);

      expect(await NotificationPermission.blocked(), isTrue);
      expect(tester.takeException(), undeclared);

      expect(await NotificationPermission.allow(), isFalse);
      expect(tester.takeException(), undeclared);
      expect(asked, isNot(contains('request')));
    });

    testWidgets('any other platform error reaches every caller', (
      WidgetTester tester,
    ) async {
      stand(
        state: 'askable',
        dialog: () => throw PlatformException(code: 'no_activity'),
      );
      final Matcher refusal = throwsA(
        isA<PlatformException>().having(
          (PlatformException error) => error.code,
          'code',
          'no_activity',
        ),
      );

      await Future.wait([
        expectLater(NotificationPermission.allow(), refusal),
        expectLater(NotificationPermission.allow(), refusal),
      ]);

      stand(state: 'askable', dialog: () => 'allowed');
      expect(
        await NotificationPermission.allow(),
        isTrue,
        reason: 'a failed call holds up no later one',
      );
    });

    testWidgets('a missing plugin is never a false "allowed"', (
      WidgetTester tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(_channel.name, (ByteData? _) async => null);

      await expectLater(
        NotificationPermission.blocked(),
        throwsA(isA<MissingPluginException>()),
      );
    });
  });

  group('debugStatusOverride', () {
    for (final NotificationPermissionStatus status
        in NotificationPermissionStatus.values) {
      testWidgets('$status answers all three without the channel', (
        WidgetTester tester,
      ) async {
        stand(state: 'askable');
        NotificationPermission.debugStatusOverride = status;
        final bool allowed = status == NotificationPermissionStatus.allowed;

        expect(await NotificationPermission.status(), status);
        expect(await NotificationPermission.blocked(), !allowed);
        expect(await NotificationPermission.allow(), allowed);
        expect(asked, isEmpty);
      });
    }
  });
}
