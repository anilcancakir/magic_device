/// The browser by the token its user agent carries, most specific first: every
/// one of them also claims to be the browsers after it.
const List<(String, String)> _browsers = [
  ('EdgiOS/', 'Edge'),
  ('EdgA/', 'Edge'),
  ('Edg/', 'Edge'),
  ('OPR/', 'Opera'),
  ('OPT/', 'Opera'),
  ('SamsungBrowser/', 'Samsung Internet'),
  ('FxiOS/', 'Firefox'),
  ('Firefox/', 'Firefox'),
  ('CriOS/', 'Chrome'),
  ('Chrome/', 'Chrome'),
  ('Safari/', 'Safari'),
];

/// The system by its token. Android also says Linux, and an iPhone also says
/// "like Mac OS X", so a Mac is told by `Macintosh`.
const List<(String, String)> _systems = [
  ('iPhone', 'iOS'),
  ('iPad', 'iPadOS'),
  ('Android', 'Android'),
  ('CrOS', 'ChromeOS'),
  ('Windows', 'Windows'),
  ('Macintosh', 'macOS'),
  ('Linux', 'Linux'),
];

/// The browser and its system out of [userAgent], such as `Chrome (macOS)`.
///
/// A browser that is not known is `Browser`, and a system that is not known is
/// left out. An iPad asks for desktop pages by default and then calls itself a
/// Mac, so it reads as one, and a browser that carries no token of its own
/// reads as the Chrome or Safari it claims to be.
String browserName(String userAgent) {
  final String browser = _match(_browsers, userAgent) ?? 'Browser';
  final String? system = _match(_systems, userAgent);

  return system == null ? browser : '$browser ($system)';
}

String? _match(List<(String, String)> names, String userAgent) {
  for (final (String token, String name) in names) {
    if (userAgent.contains(token)) return name;
  }

  return null;
}
