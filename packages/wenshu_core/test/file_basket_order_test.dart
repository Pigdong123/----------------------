import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/utils/file_basket_order.dart';
import 'package:wenshu_core/core/widgets/file_basket_style.dart';

BasketGroupInput _group(
  String key,
  String label,
  int count,
  Set<String> exts,
  Set<String> targets,
) => BasketGroupInput(
  key: key,
  label: label,
  count: count,
  exts: exts,
  targets: targets,
);

void main() {
  test('format group icons cover high frequency formats', () {
    expect(FileBasketStyle.formatIcon('pdf'), Icons.picture_as_pdf_outlined);
    expect(FileBasketStyle.formatIcon('doc'), Icons.description_outlined);
    expect(FileBasketStyle.formatIcon('docx'), Icons.description_outlined);
    expect(FileBasketStyle.formatIcon('ppt'), Icons.slideshow_outlined);
    expect(FileBasketStyle.formatIcon('xlsx'), Icons.table_chart_outlined);
    expect(FileBasketStyle.formatIcon('jpg'), Icons.photo_outlined);
    expect(FileBasketStyle.formatIcon('png'), Icons.image_outlined);
    expect(FileBasketStyle.formatIcon('gif'), Icons.gif_box_outlined);
    expect(FileBasketStyle.formatIcon('mp4'), Icons.movie_outlined);
    expect(FileBasketStyle.formatIcon('mp3'), Icons.audiotrack_outlined);
    expect(FileBasketStyle.formatIcon('srt'), Icons.subtitles_outlined);
    expect(FileBasketStyle.formatIcon('zip'), Icons.folder_zip_outlined);
    expect(
      FileBasketStyle.formatIcon('unknown'),
      Icons.insert_drive_file_outlined,
    );
    expect(
      FileBasketStyle.groupIcon('group:docDocx', 'DOC/DOCX'),
      Icons.description_outlined,
    );
    expect(FileBasketStyle.groupIcon('invalid', '非法格式'), Icons.block_outlined);
  });

  test('fewer files sort first within the same cluster', () {
    final ordered = orderBasketGroups([
      _group('ext:pdf', 'PDF', 3, {'pdf'}, {'docx'}),
      _group('ext:png', 'PNG', 1, {'png'}, {'jpg'}),
    ]);
    expect(ordered.map((g) => g.key), ['ext:png', 'ext:pdf']);
  });

  test('groups sharing a target format stay adjacent', () {
    final ordered = orderBasketGroups([
      _group('ext:pdf', 'PDF', 2, {'pdf'}, {'pdf'}),
      _group('ext:mp4', 'MP4', 1, {'mp4'}, {'png'}),
      _group('ext:docx', 'DOCX', 2, {'docx'}, {'png'}),
    ]);
    expect(ordered.map((g) => g.key), ['ext:mp4', 'ext:docx', 'ext:pdf']);
  });

  test('equal count falls back to commonness then label', () {
    final ordered = orderBasketGroups([
      _group('ext:mp4', 'MP4', 1, {'mp4'}, {'a'}),
      _group('ext:pdf', 'PDF', 1, {'pdf'}, {'b'}),
      _group('ext:zzz', 'ZZZ', 1, {'zzz'}, {'c'}),
      _group('ext:aaa', 'AAA', 1, {'aaa'}, {'d'}),
    ]);
    expect(ordered.map((g) => g.key), [
      'ext:pdf',
      'ext:mp4',
      'ext:aaa',
      'ext:zzz',
    ]);
  });

  test('invalid group always stays last', () {
    final ordered = orderBasketGroups([
      _group('invalid', '非法格式', 1, {}, {}),
      _group('ext:pdf', 'PDF', 1, {'pdf'}, {'docx'}),
    ]);
    expect(ordered.map((g) => g.key), ['ext:pdf', 'invalid']);
  });

  test('target format icons are distinguishable and unknown has stable fallback', () {
    final icons = <String, IconData>{
      for (final f in ['pdf', 'webp', 'docx', 'png', 'mp3', 'mp4'])
        f: FileBasketStyle.formatIcon(f),
    };
    expect(icons.values.toSet().length, 6, reason: '高频目标格式图标应彼此可区分');
    expect(icons['pdf'], Icons.picture_as_pdf_outlined);
    expect(icons['webp'], Icons.photo_library_outlined);
    expect(icons['docx'], Icons.description_outlined);
    expect(icons['png'], Icons.image_outlined);
    expect(icons['mp3'], Icons.audiotrack_outlined);
    expect(icons['mp4'], Icons.movie_outlined);
    expect(
      FileBasketStyle.formatIcon('weird'),
      FileBasketStyle.formatIcon('WEIRD'),
    );
    expect(
      FileBasketStyle.formatIcon('weird'),
      Icons.insert_drive_file_outlined,
    );
  });

  test('target format colors are stable and reuse category palette', () {
    expect(
      FileBasketStyle.formatColor('pdf'),
      FileBasketStyle.formatColor('DOCX'),
    );
    expect(
      FileBasketStyle.formatColor('webp'),
      FileBasketStyle.categoryColor('image'),
    );
    expect(
      FileBasketStyle.formatColor('mp3'),
      FileBasketStyle.formatColor('wav'),
    );
    expect(
      FileBasketStyle.formatColor('unknown-x'),
      FileBasketStyle.formatColor('other-fallback'),
    );
  });

  group('orderTargetFormatGroups', () {
    List<String> order(List<TargetFormatGroupInput> input) =>
        orderTargetFormatGroups(input).map((g) => g.format).toList();

    test('fewer tasks sort first when commonness is comparable', () {
      // 未知格式兜底常用度相同：数量 1 < 3
      expect(
        order(const [
          TargetFormatGroupInput(format: 'zeta', count: 3),
          TargetFormatGroupInput(format: 'alpha', count: 1),
        ]),
        ['alpha', 'zeta'],
      );
    });

    test('same count prefers higher commonness (smaller rank)', () {
      expect(
        order(const [
          TargetFormatGroupInput(format: 'webp', count: 2),
          TargetFormatGroupInput(format: 'pdf', count: 2),
          TargetFormatGroupInput(format: 'mp3', count: 2),
        ]),
        ['pdf', 'webp', 'mp3'],
      );
    });

    test('count weight and commonness weight combine as 70/30', () {
      // pdf: 0.7*(1/3)+0.3*0=0.2333；webp: 0.7*1+0.3*1=1.0 -> pdf 在前
      expect(
        order(const [
          TargetFormatGroupInput(format: 'webp', count: 3),
          TargetFormatGroupInput(format: 'pdf', count: 1),
        ]),
        ['pdf', 'webp'],
      );
      // 同为 1 项时按常用度：pdf 在 unknown 前
      expect(
        order(const [
          TargetFormatGroupInput(format: 'unknown', count: 1),
          TargetFormatGroupInput(format: 'pdf', count: 1),
        ]),
        ['pdf', 'unknown'],
      );
    });

    test('tie breaks by format name deterministically regardless of input order', () {
      const input = [
        TargetFormatGroupInput(format: 'zzz', count: 2),
        TargetFormatGroupInput(format: 'aaa', count: 2),
        TargetFormatGroupInput(format: 'mmm', count: 2),
      ];
      expect(order(input), ['aaa', 'mmm', 'zzz']);
      expect(order(input.reversed.toList()), ['aaa', 'mmm', 'zzz']);
    });

    test('unknown formats stay behind known formats at equal count', () {
      expect(
        order(const [
          TargetFormatGroupInput(format: 'custom', count: 1),
          TargetFormatGroupInput(format: 'mp4', count: 1),
          TargetFormatGroupInput(format: 'pdf', count: 1),
        ]),
        ['pdf', 'mp4', 'custom'],
      );
    });

    test('single group returns unchanged', () {
      const input = [TargetFormatGroupInput(format: 'webp', count: 9)];
      final result = orderTargetFormatGroups(input);
      expect(result.map((g) => g.format).toList(), ['webp']);
      expect(result.first.count, 9);
    });
  });
}
