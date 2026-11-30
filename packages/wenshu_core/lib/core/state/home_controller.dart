import 'package:flutter/widgets.dart';

/// P1-B 临时 home：唯一 home = HomeShell 上传 tab（index 0）。
/// P2/R3 建立正式首页时，只替换本类的目标实现，入口组件与位置不变。
class HomeController {
  HomeController._();

  static final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);

  static void goHome(BuildContext context) {
    final navigator = Navigator.of(context);
    final atFirstRoute = !navigator.canPop();
    // 已在 home tab 且无推入页：无操作，不 pop、不闪烁
    if (atFirstRoute && tabIndex.value == 0) {
      return;
    }
    navigator.popUntil((route) => route.isFirst);
    tabIndex.value = 0;
  }
}
