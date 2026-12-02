import 'package:flutter_test/flutter_test.dart';
import 'package:wenshu_core/core/api/api_exception.dart';
import 'package:wenshu_core/models/models.dart';

Map<String, dynamic> _item({
  bool success = false,
  int? taskId,
  int? errorCode,
}) => {
  'clientItemId': 'item',
  'success': success,
  'taskId': taskId,
  'status': success ? 'QUEUED' : null,
  'errorCode': errorCode,
  'errorCodeName': errorCode == 1012 ? 'QUEUE_FULL' : null,
  'message': success ? null : '创建失败',
};

BatchCreateResult _batch({
  required int created,
  required int failed,
  required List<Map<String, dynamic>> items,
  String status = 'ALL_FAILED',
}) => BatchCreateResult.fromJson({
  'batchId': created == 0 ? null : 10,
  'name': null,
  'status': status,
  'total': items.length,
  'created': created,
  'failed': failed,
  'items': items,
});

void main() {
  test('422 ApiException preserves batch data for structured parsing', () {
    final error = ApiException(
      422,
      '批次全部失败，未创建批次',
      data: _batch(
        created: 0,
        failed: 2,
        items: [_item(errorCode: 1012), _item(errorCode: 1012)],
      ).toJsonForTest,
    );
    final result = BatchCreateResult.tryParse(error.data);
    expect(error.code, 422);
    expect(result, isNotNull);
    expect(result!.status, 'ALL_FAILED');
    expect(result.created, 0);
    expect(result.items, hasLength(2));
    expect(result.allQueueFull, isTrue);
  });

  test('all failed items with 1012 require queue dialog', () {
    final result = _batch(
      created: 0,
      failed: 2,
      items: [_item(errorCode: 1012), _item(errorCode: 1012)],
    );
    expect(result.allQueueFull, isTrue);
    expect(result.hasQueueFull, isTrue);
  });

  test('partial 1012 keeps partial-success path', () {
    final result = _batch(
      created: 1,
      failed: 1,
      status: 'PARTIAL',
      items: [
        _item(success: true, taskId: 122),
        _item(errorCode: 1012),
      ],
    );
    expect(result.hasQueueFull, isTrue);
    expect(result.allQueueFull, isFalse);
    expect(result.items.first.taskId, 122);
  });

  test('non-1012 total failure stays on generic failure path', () {
    final result = _batch(
      created: 0,
      failed: 2,
      items: [_item(errorCode: 1003), _item(errorCode: 1003)],
    );
    expect(result.hasQueueFull, isFalse);
    expect(result.allQueueFull, isFalse);
  });

  test('partial success without queue error does not regress', () {
    final result = _batch(
      created: 1,
      failed: 1,
      status: 'PARTIAL',
      items: [_item(success: true, taskId: 8), _item(errorCode: 1003)],
    );
    expect(result.hasQueueFull, isFalse);
    expect(result.allQueueFull, isFalse);
    expect(BatchCreateResult.tryParse('not batch data'), isNull);
  });
}

extension on BatchCreateResult {
  Map<String, dynamic> get toJsonForTest => {
    'batchId': batchId,
    'name': name,
    'status': status,
    'total': total,
    'created': created,
    'failed': failed,
    'items': items
        .map(
          (item) => {
            'clientItemId': item.clientItemId,
            'success': item.success,
            'taskId': item.taskId,
            'status': item.status,
            'errorCode': item.errorCode,
            'errorCodeName': item.errorCodeName,
            'message': item.message,
          },
        )
        .toList(),
  };
}
