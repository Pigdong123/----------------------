import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'core/auth/session.dart';
import 'core/state/app_route_observer.dart';
import 'core/state/app_scope.dart';
import 'core/theme/app_theme.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

class WenshuApp extends StatelessWidget {
  final AppSession session;

  const WenshuApp({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: session,
      builder: (context, _) {
        return AppScope(
          session: session,
          child: MaterialApp(
            title: '文枢',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
            localizationsDelegates: const [
              // Material/Cupertino 委托必须来自与 widget 相同的包（material_ui / cupertino_ui），
              // 否则 material_ui 的 TextField 找不到自己类型的 MaterialLocalizations
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            navigatorObservers: [appRouteObserver],
            home: session.isLoggedIn ? const HomeShell() : const LoginScreen(),
          ),
        );
      },
    );
  }
}
