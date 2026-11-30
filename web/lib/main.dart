import 'package:flutter/widgets.dart';
import 'package:wenshu_core/app.dart';
import 'package:wenshu_core/core/auth/session.dart';
import 'package:wenshu_core/core/utils/guest_unload.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = AppSession();
  await session.load();
  installGuestUnload(() => session.token, () => session.baseUrl);
  runApp(WenshuApp(session: session));
}