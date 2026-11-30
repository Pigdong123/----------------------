import 'package:flutter_test/flutter_test.dart';

import 'package:wenshu_core/core/layout/home_layout.dart';

void main() {
  test('layout mode keeps rail for desktop widths and bar for narrow widths', () {
    expect(homeLayoutModeForWidth(1440), HomeLayoutMode.rail);
    expect(homeLayoutModeForWidth(900), HomeLayoutMode.rail);
    expect(homeLayoutModeForWidth(800), HomeLayoutMode.rail);
    expect(homeLayoutModeForWidth(720), HomeLayoutMode.rail);
    expect(homeLayoutModeForWidth(719), HomeLayoutMode.bar);
    expect(homeLayoutModeForWidth(600), HomeLayoutMode.bar);
    expect(homeLayoutModeForWidth(400), HomeLayoutMode.bar);
    expect(homeLayoutLabel(HomeLayoutMode.rail), '左侧 NavigationRail');
    expect(homeLayoutLabel(HomeLayoutMode.bar), '底部 NavigationBar');
  });
}
