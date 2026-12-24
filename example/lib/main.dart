import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:magic_device/magic_device.dart';

void main() => runApp(const ExampleApp());

/// A sign-in code that stays out of the app switcher on Android and iOS; on
/// macOS it is an ordinary page.
class SecurePage extends StatelessWidget {
  const SecurePage({super.key});

  @override
  Widget build(BuildContext context) {
    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(title: const Text('magic_device: SecureScreen')),
        body: const Center(child: Text('Your code: 482 913')),
      ),
    );
  }
}

/// One button that toggles the window's fullscreen, and a log of every change
/// the window reports, so the will-notification can be seen landing before the
/// did-notification whether the change came from the button or from the
/// window's own green button.
class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final WindowFullscreen _fullscreen = WindowFullscreen.instance;

  final List<String> _log = [];

  @override
  void initState() {
    super.initState();
    _fullscreen.addListener(_record);
  }

  @override
  void dispose() {
    _fullscreen.removeListener(_record);
    super.dispose();
  }

  /// Logs on screen and to the console, so a run from a terminal shows the
  /// same order.
  void _record() {
    final String entry = _describe();
    debugPrint('magic_device_example: $entry');
    setState(() => _log.add(entry));
  }

  /// Names the notification a change came from: a transitioning state is a
  /// will-notification toward [WindowFullscreen.target], a settled one a
  /// did-notification at [WindowFullscreen.active].
  String _describe() {
    if (_fullscreen.transitioning) {
      return _fullscreen.target ? 'willEnterFullScreen' : 'willExitFullScreen';
    }

    return _fullscreen.active ? 'didEnterFullScreen' : 'didExitFullScreen';
  }

  /// Asks for the notification permission, or opens its settings once the
  /// system will not ask again, and logs the answer.
  Future<void> _allowNotifications() async {
    try {
      final bool allowed = await NotificationPermission.allow();
      if (!mounted) return;

      setState(() => _log.add('notifications allowed: $allowed'));
    } on PlatformException catch (error) {
      if (!mounted) return;

      setState(() => _log.add('notifications not asked: $error'));
    }
  }

  Future<void> _toggle() async {
    try {
      await _fullscreen.toggle();
    } on Exception catch (error) {
      setState(() => _log.add('toggle refused: $error'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('magic_device: WindowFullscreen')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'available ${_fullscreen.available}, '
                'active ${_fullscreen.active}, '
                'target ${_fullscreen.target}, '
                'transitioning ${_fullscreen.transitioning}',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _fullscreen.available ? _toggle : null,
                child: const Text('Toggle fullscreen'),
              ),
              const SizedBox(height: 16),
              Builder(
                builder: (BuildContext context) => OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const SecurePage(),
                    ),
                  ),
                  child: const Text('Open a secure page'),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _allowNotifications,
                child: const Text('Allow notifications'),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  children: [
                    for (final (int index, String entry) in _log.indexed)
                      Text('${index + 1}. $entry'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
