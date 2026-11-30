import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../utils/constants.dart';

/// R3 支持格式网格：按 category 分组、响应式列数、轻量渐入。
class FormatGrid extends StatelessWidget {
  final FormatCatalog catalog;

  const FormatGrid({super.key, required this.catalog});

  @override
  Widget build(BuildContext context) {
    final categories = <String>[
      ...formatCategoryOrder.where(catalog.grouped.containsKey),
      ...catalog.grouped.keys.where((key) => !formatCategoryOrder.contains(key)).toList()
        ..sort(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final category in categories)
          if ((catalog.grouped[category] ?? const []).isNotEmpty)
            _categorySection(context, category, catalog.grouped[category]!),
      ],
    );
  }

  Widget _categorySection(
    BuildContext context,
    String category,
    List<FormatOption> options,
  ) {
    final label = formatCategoryLabels[category] ?? category;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_categoryIcon(category), size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${options.length} 项',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final columns = width >= 1100
                  ? 4
                  : width >= 700
                  ? 3
                  : width >= 480
                  ? 2
                  : 1;
              const spacing = 8.0;
              final itemWidth =
                  (width - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (var i = 0; i < options.length; i++)
                    SizedBox(
                      width: itemWidth,
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: (i % columns) * 6.0,
                        ),
                        child: FormatFadeIn(
                          delayMs: i * 35,
                          child: _FormatCard(
                            key: ValueKey(
                              'format-${options[i].sourceExt}-${options[i].targetExt}',
                            ),
                            option: options[i],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'document':
        return Icons.description_outlined;
      case 'audio':
        return Icons.audiotrack_outlined;
      case 'image':
        return Icons.image_outlined;
      case 'video':
        return Icons.movie_outlined;
      case 'subtitle':
        return Icons.subtitles_outlined;
      case 'ocr':
        return Icons.text_fields_outlined;
      default:
        return Icons.extension_outlined;
    }
  }
}

class _FormatCard extends StatelessWidget {
  final FormatOption option;

  const _FormatCard({super.key, required this.option});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final available = option.available;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: available ? null : scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label:
                  '${option.sourceExt.toUpperCase()} → ${option.targetExt.toUpperCase()}',
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        option.sourceExt.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        Icons.arrow_forward,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        option.targetExt.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              option.engine,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (!available) ...[
              const SizedBox(height: 4),
              Text(
                '当前环境不可用',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class FormatFadeIn extends StatelessWidget {
  final Widget child;
  final int delayMs;

  const FormatFadeIn({super.key, required this.child, required this.delayMs});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
