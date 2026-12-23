import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/src/secure/secure_screen.dart';

const MethodChannel _channel = MethodChannel('magic_device/secure_screen');

const TargetPlatformVariant _nativeHalves = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// Draws the frames a turn-off could be waiting for, and a spare one.
Future<void> _pumpPastTurnOff(WidgetTester tester) async {
  for (int frame = 0; frame < 3; frame++) {
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Object?> sent;

  void answerWith(Future<Object?>? Function(MethodCall call)? handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, handler);
  }

  setUp(() {
    sent = [];
    answerWith((MethodCall call) async {
      expect(call.method, 'setSecure');
      sent.add(call.arguments);

      return null;
    });
  });

  tearDown(() {
    SecureScreen.resetProtection();
    answerWith(null);
  });

  testWidgets('builds its child and nothing around it', (
    WidgetTester tester,
  ) async {
    const Widget child = SizedBox(width: 10, height: 10);
    await tester.pumpWidget(const SecureScreen(child: child));

    final List<Widget> built = [];
    tester
        .element(find.byType(SecureScreen))
        .visitChildren((Element element) => built.add(element.widget));

    expect(built, [same(child)]);
  });

  testWidgets('is on while mounted and off once unmounted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    expect(sent, [true]);

    await tester.pumpWidget(const SizedBox());
    await _pumpPastTurnOff(tester);
    expect(sent, [true, false]);
  }, variant: _nativeHalves);

  testWidgets('turning on is sent while the screen is being built', (
    WidgetTester tester,
  ) async {
    // The first widget of a test is built outside a frame.
    await tester.pumpWidget(const SizedBox());
    final List<SchedulerPhase> phases = [];
    answerWith((MethodCall call) async {
      phases.add(tester.binding.schedulerPhase);

      return null;
    });

    await tester.pumpWidget(const SecureScreen(child: SizedBox()));

    expect(phases, [SchedulerPhase.persistentCallbacks]);
  });

  testWidgets('turning off waits a frame past the one without the screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));

    await tester.pumpWidget(const SizedBox());
    expect(sent, [true], reason: 'the frame may not be on the display yet');
    expect(
      tester.binding.hasScheduledFrame,
      isTrue,
      reason: 'an app that has gone still must turn it off too',
    );

    await tester.pump();
    expect(sent, [true, false]);
  });

  testWidgets('a screen that arrives while turning off keeps it on', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    await _pumpPastTurnOff(tester);
    expect(sent, [true]);

    await tester.pumpWidget(const SizedBox());
    expect(sent, [true], reason: 'its own turn-off waits in full');
    await tester.pump();
    expect(sent, [true, false]);
  });

  testWidgets('several screens letting go turn it off once', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const Column(
        children: [
          SecureScreen(child: SizedBox()),
          SecureScreen(child: SizedBox()),
          SecureScreen(child: SizedBox()),
        ],
      ),
    );
    await tester.pumpWidget(
      const Column(children: [SecureScreen(child: SizedBox())]),
    );
    await tester.pumpWidget(const SizedBox());
    await _pumpPastTurnOff(tester);

    expect(sent, [true, false]);
  });

  testWidgets('a rebuild sends nothing', (WidgetTester tester) async {
    await tester.pumpWidget(
      const SecureScreen(child: Text('a', textDirection: TextDirection.ltr)),
    );
    await tester.pumpWidget(
      const SecureScreen(child: Text('b', textDirection: TextDirection.ltr)),
    );

    expect(sent, [true]);
  });

  testWidgets('two holders keep it on until the last lets go', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const SecureScreen(
        key: ValueKey<String>('outer'),
        child: SecureScreen(child: SizedBox()),
      ),
    );
    expect(sent, [true]);

    await tester.pumpWidget(
      const SecureScreen(key: ValueKey<String>('outer'), child: SizedBox()),
    );
    await _pumpPastTurnOff(tester);
    expect(sent, [true]);

    await tester.pumpWidget(const SizedBox());
    await _pumpPastTurnOff(tester);
    expect(sent, [true, false]);
  });

  testWidgets('follows the ticker mode around it', (WidgetTester tester) async {
    Widget page({required bool showing}) => TickerMode(
      enabled: showing,
      child: const SecureScreen(child: SizedBox()),
    );

    await tester.pumpWidget(page(showing: false));
    expect(sent, isEmpty);

    await tester.pumpWidget(page(showing: true));
    expect(sent, [true]);

    await tester.pumpWidget(page(showing: false));
    await _pumpPastTurnOff(tester);
    expect(sent, [true, false]);
  });

  testWidgets('a handover inside one frame never turns it off', (
    WidgetTester tester,
  ) async {
    // The first lets go before the second takes hold, within one build.
    Widget tabs(int selected) => Column(
      children: [
        for (int index = 0; index < 2; index++)
          TickerMode(
            enabled: index == selected,
            child: const SecureScreen(child: SizedBox()),
          ),
      ],
    );

    await tester.pumpWidget(tabs(0));
    await tester.pumpWidget(tabs(1));
    await _pumpPastTurnOff(tester);

    expect(sent, [true]);
  });

  testWidgets('a reset forgets a screen that is still mounted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    SecureScreen.resetProtection();
    await tester.pumpWidget(const SizedBox());
    await _pumpPastTurnOff(tester);
    expect(sent, [true]);

    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    expect(sent, [true, true]);
  });

  testWidgets('a reset forgets a turn-off that is still waiting', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    await tester.pumpWidget(const SizedBox());
    SecureScreen.resetProtection();
    await _pumpPastTurnOff(tester);

    expect(sent, [true]);
  });

  group('under a navigator', () {
    late GlobalKey<NavigatorState> navigator;

    setUp(() => navigator = GlobalKey<NavigatorState>());

    PageRoute<T> page<T>(Widget child, {RouteSettings? settings}) =>
        PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (_, _, _) => child,
        );

    Future<void> pumpSecureHome(WidgetTester tester) => tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
            page<T>(Builder(builder: builder), settings: settings),
        home: const SecureScreen(child: Text('code')),
      ),
    );

    testWidgets('a covered page lets go, and takes it back as the pop starts', (
      WidgetTester tester,
    ) async {
      await pumpSecureHome(tester);
      navigator.currentState!.push(page<void>(const SizedBox()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(sent, [true], reason: 'the page is still painted under the push');

      await tester.pumpAndSettle();
      expect(sent, [true, false]);

      navigator.currentState!.pop();
      await tester.pump();
      expect(sent, [true, false, true]);

      await tester.pumpAndSettle();
      expect(sent, [true, false, true]);
    });

    testWidgets('a secure page over a secure page never turns it off', (
      WidgetTester tester,
    ) async {
      await pumpSecureHome(tester);
      navigator.currentState!.push(
        page<void>(const SecureScreen(child: SizedBox())),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.pushReplacement(
        page<void>(const SecureScreen(child: SizedBox())),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      await tester.pumpAndSettle();

      expect(sent, [true]);
    });

    testWidgets('a dialog on top keeps it', (WidgetTester tester) async {
      await pumpSecureHome(tester);
      navigator.currentState!.push(
        RawDialogRoute<void>(pageBuilder: (_, _, _) => const Text('dialog')),
      );
      await tester.pumpAndSettle();

      expect(find.text('dialog'), findsOneWidget);
      expect(sent, [true]);
    });
  });

  testWidgets(
    'a desktop never opens the channel',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const SecureScreen(
          child: Text('code', textDirection: TextDirection.ltr),
        ),
      );
      expect(find.text('code'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pumpPastTurnOff(tester);
      expect(sent, isEmpty);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    }),
  );

  testWidgets('a missing plugin is quiet', (WidgetTester tester) async {
    // The messenger answers null for a channel nobody handles, which is what
    // invokeMethod turns into a MissingPluginException.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(_channel.name, (ByteData? _) async {
          sent.add('asked');

          return null;
        });

    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    await tester.pumpWidget(const SizedBox());
    await _pumpPastTurnOff(tester);

    expect(sent, ['asked', 'asked']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('any other platform error is reported', (
    WidgetTester tester,
  ) async {
    final Matcher refusal = isA<PlatformException>().having(
      (PlatformException error) => error.code,
      'code',
      'refused',
    );
    answerWith(
      (MethodCall call) async => throw PlatformException(code: 'refused'),
    );

    await tester.pumpWidget(const SecureScreen(child: SizedBox()));
    expect(tester.takeException(), refusal);

    await tester.pumpWidget(const SizedBox());
    await _pumpPastTurnOff(tester);
    expect(tester.takeException(), refusal);
  });
}
