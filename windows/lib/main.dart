import 'package:flutter/widgets.dart';
import 'package:wenshu_core/app.dart';
import 'package:wenshu_core/core/auth/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = AppSession();
  await session.load();
  runApp(WenshuApp(session: session));
}