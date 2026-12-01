import 'package:flutter_test/flutter_test.dart';

import 'package:wenshu_core/core/utils/constants.dart';

void main() {
  test('pending category mapping covers valid and invalid files', () {
    expect(pendingCategoryForExt('docx'), 'document');
    expect(pendingCategoryForExt('wav'), 'audio');
    expect(pendingCategoryForExt('png'), 'image');
    expect(pendingCategoryForExt('mp4'), 'video');
    expect(pendingCategoryForExt('srt'), 'subtitle');
    expect(pendingCategoryForExt('exe'), 'invalid');
    expect(pendingCategoryForExt(''), 'invalid');
    expect(pendingCategoryLabel('invalid'), '非法格式');
    expect(pendingCategoryLabel('document'), '文档');
  });

  test('batch limits match user decision', () {
    expect(guestBatchMaxFiles, 100);
    expect(guestBatchMaxTotalBytes, 200 * 1024 * 1024);
    expect(memberBatchMaxTotalBytes, 500 * 1024 * 1024);
    expect(maxUploadBytes, 200 * 1024 * 1024);
  });
}
