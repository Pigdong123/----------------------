// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

String homeRouteFragment() {
  final hash = html.window.location.hash;
  if (hash.isNotEmpty && hash != '#') {
    return hash;
  }
  return html.window.location.search ?? '';
}

void persistHomeRoute(int index) {
  const names = {
    1: 'tasks',
    2: 'files',
    3: 'offline',
    4: 'profile',
  };
  final path = html.window.location.pathname;
  final tab = names[index];
  final url = tab == null ? path : '$path?tab=$tab';
  html.window.history.replaceState(null, '', url);
}
