enum HomeLayoutMode { rail, bar }

const double homeRailBreakpoint = 720;

HomeLayoutMode homeLayoutModeForWidth(double width) =>
    width >= homeRailBreakpoint ? HomeLayoutMode.rail : HomeLayoutMode.bar;

String homeLayoutLabel(HomeLayoutMode mode) => switch (mode) {
  HomeLayoutMode.rail => '左侧 NavigationRail',
  HomeLayoutMode.bar => '底部 NavigationBar',
};
