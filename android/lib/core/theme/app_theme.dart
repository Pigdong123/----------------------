import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color seed = Color(0xFF0B6E99);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: seed),
    scaffoldBackgroundColor: const Color(0xFFF4F7FA),
    appBarTheme: const AppBarTheme(centerTitle: false),
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    ),
  );
}
