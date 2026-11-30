import 'package:flutter_test/flutter_test.dart';

import 'package:wenshu_core/models/models.dart';

void main() {
  test('FormatCatalog parses total/formats/grouped without hardcoding', () {
    final catalog = FormatCatalog.fromJson({
      'total': 2,
      'formats': [
        {
          'sourceExt': 'png',
          'targetExt': 'webp',
          'engine': 'IMAGEMAGICK',
          'category': 'image',
          'available': true,
        },
        {
          'sourceExt': 'docx',
          'targetExt': 'pdf',
          'engine': 'LIBREOFFICE',
          'category': 'document',
          'available': false,
        },
      ],
      'grouped': {
        'image': [
          {
            'sourceExt': 'png',
            'targetExt': 'webp',
            'engine': 'IMAGEMAGICK',
            'category': 'image',
            'available': true,
          },
        ],
        'document': [
          {
            'sourceExt': 'docx',
            'targetExt': 'pdf',
            'engine': 'LIBREOFFICE',
            'category': 'document',
            'available': false,
          },
        ],
      },
    });

    expect(catalog.total, 2);
    expect(catalog.formats, hasLength(2));
    expect(catalog.grouped['image'], hasLength(1));
    expect(catalog.grouped['document'], hasLength(1));
    expect(catalog.grouped['image']!.first.targetExt, 'webp');
    expect(catalog.grouped['document']!.first.available, isFalse);
  });
}
