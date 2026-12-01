import 'package:flutter/widgets.dart';

import '../auth/session.dart';

class AppScope extends InheritedNotifier<AppSession> {
  const AppScope({
    super.key,
    required AppSession session,
    required super.child,
  }) : super(notifier: session);

  static AppSession of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未挂载到 Widget 树');
    return scope!.notifier!;
  }

  static AppSession read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未挂载到 Widget 树');
    return scope!.notifier!;
  }

  static AppSession? maybeRead(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
}
