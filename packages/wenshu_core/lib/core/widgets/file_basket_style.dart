import 'package:material_ui/material_ui.dart';

class FileBasketStyle {
  static const _colors = <String, Color>{
    'document': Color(0xFF3B82F6),
    'audio': Color(0xFF8B5CF6),
    'image': Color(0xFF22C55E),
    'video': Color(0xFFF97316),
    'subtitle': Color(0xFF06B6D4),
    'other': Color(0xFF64748B),
    'invalid': Color(0xFFEF4444),
  };

  static Color categoryColor(String category) =>
      _colors[category] ?? _colors['other']!;

  static const _groupColors = <String, Color>{
    'group:jpgJpeg': Color(0xFF22C55E),
    'group:docDocx': Color(0xFF3B82F6),
    'group:pptPptx': Color(0xFFF97316),
    'group:tifTiff': Color(0xFF06B6D4),
    'invalid': Color(0xFFEF4444),
  };

  static const _fallback = <Color>[
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFF22C55E),
    Color(0xFFF97316),
    Color(0xFF06B6D4),
    Color(0xFF64748B),
  ];

  static Color groupColor(String key) {
    if (key == 'invalid') return _groupColors['invalid']!;
    final fixed = _groupColors[key];
    if (fixed != null) return fixed;
    final index = key.codeUnits.fold<int>(0, (a, b) => a + b) % _fallback.length;
    return _fallback[index];
  }

  static Color bandColor(String category, ColorScheme scheme) {
    final color = groupColor(category);
    return Color.alphaBlend(color.withValues(alpha: 0.22), scheme.surface);
  }

  static IconData categoryIcon(String category) => switch (category) {
        'document' => Icons.description_outlined,
        'audio' => Icons.audiotrack_outlined,
        'image' => Icons.image_outlined,
        'video' => Icons.movie_outlined,
        'subtitle' => Icons.subtitles_outlined,
        'invalid' => Icons.block_outlined,
        _ => Icons.category_outlined,
      };
}
