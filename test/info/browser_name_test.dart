import 'package:flutter_test/flutter_test.dart';
import 'package:magic_device/src/info/browser_name.dart';

const String _webKit = 'AppleWebKit/537.36 (KHTML, like Gecko)';

void main() {
  const Map<String, String> agents = {
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) $_webKit '
            'Chrome/143.0.0.0 Safari/537.36':
        'Chrome (macOS)',
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) $_webKit '
            'Chrome/143.0.0.0 Safari/537.36 Edg/143.0.0.0':
        'Edge (Windows)',
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) $_webKit '
            'Chrome/143.0.0.0 Safari/537.36 OPR/120.0.0.0':
        'Opera (Windows)',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 16_5 like Mac OS X) $_webKit '
            'Version/16.5 Mobile/15E148 Safari/604.1 OPT/4.2.1':
        'Opera (iOS)',
    'Mozilla/5.0 (Linux; Android 10; K) $_webKit '
            'SamsungBrowser/29.0 Chrome/136.0.0.0 Mobile Safari/537.36':
        'Samsung Internet (Android)',
    'Mozilla/5.0 (Linux; Android 10; K) $_webKit '
            'Chrome/143.0.0.0 Mobile Safari/537.36 EdgA/143.0.0.0':
        'Edge (Android)',
    'Mozilla/5.0 (X11; Linux x86_64; rv:146.0) Gecko/20100101 Firefox/146.0':
        'Firefox (Linux)',
    'Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) $_webKit '
            'Chrome/143.0.0.0 Safari/537.36':
        'Chrome (ChromeOS)',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) $_webKit '
            'Version/26.0 Mobile/15E148 Safari/604.1':
        'Safari (iOS)',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) $_webKit '
            'CriOS/143.0.0.0 Mobile/15E148 Safari/604.1':
        'Chrome (iOS)',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) $_webKit '
            'FxiOS/146.0 Mobile/15E148 Safari/604.1':
        'Firefox (iOS)',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) $_webKit '
            'Version/18.0 EdgiOS/143.0.0.0 Mobile/15E148 Safari/604.1':
        'Edge (iOS)',
    'Mozilla/5.0 (iPad; CPU OS 18_7 like Mac OS X) $_webKit '
            'Version/26.0 Mobile/15E148 Safari/604.1':
        'Safari (iPadOS)',
    'Mozilla/5.0 Firefox/146.0': 'Firefox',
    'Something/1.0 (Windows NT 10.0)': 'Browser (Windows)',
    'Something/1.0': 'Browser',
    '': 'Browser',
  };

  for (final MapEntry(key: agent, value: name) in agents.entries) {
    test('"$agent" is $name', () => expect(browserName(agent), name));
  }
}
