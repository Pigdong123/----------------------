import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/auth/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = AppSession();
  await session.load();
  runApp(WenshuApp(session: session));
}
