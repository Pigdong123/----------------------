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
}
