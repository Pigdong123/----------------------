import 'home_route_stub.dart'
    if (dart.library.html) 'home_route_web.dart' as route;

/// P2 深链接：读取 Web hash/query，并映射到 HomeShell tab。
/// 支持 /#/tasks、/?tab=tasks；首页为 0。
String homeRouteFragment() => route.homeRouteFragment();

void persistHomeRoute(int index) => route.persistHomeRoute(index);

bool homeEntryVisible(int tabIndex) => tabIndex != 0;

int _tabForName(String name) {
  switch (name.toLowerCase()) {
    case 'tasks':
      return 1;
    case 'files':
      return 2;
    case 'offline':
      return 3;
    case 'profile':
      return 4;
    default:
      return 0;
  }
}

int homeTabFromFragment(String fragment) {
  var path = fragment.trim();
  final query = path.indexOf('?');
  if (query >= 0) {
    final params = Uri.splitQueryString(path.substring(query + 1));
    final tab = params['tab'];
    if (tab != null) {
      return _tabForName(tab);
    }
    path = path.substring(0, query);
  }
  while (path.startsWith('#') || path.startsWith('/')) {
    path = path.substring(1);
  }
  return _tabForName(path);
}
