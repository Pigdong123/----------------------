import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:material_ui/material_ui.dart' hide GlobalMaterialLocalizations;

import 'core/auth/session.dart';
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
              // Flutter 3.50 起 Material/Cupertino 本地化委托迁移到 material_ui / cupertino_ui，
              // 这里暂时保留 flutter_localizations 的实现，行为不变，仅屏蔽弃用提示
              // ignore: deprecated_member_use
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              // ignore: deprecated_member_use
              GlobalCupertinoLocalizations.delegate,
            ],
            home: session.isLoggedIn ? const HomeShell() : const LoginScreen(),
          ),
        );
      },
    );
  }
}
