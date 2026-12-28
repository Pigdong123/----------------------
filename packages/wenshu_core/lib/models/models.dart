import '../core/utils/json_utils.dart';

class User {
  final int id;
  final String username;
  final String role;
  final String? token;

  const User({
    required this.id,
    required this.username,
    required this.role,
    this.token,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: asInt(json['id']),
    username: asString(json['username']),
    role: asString(json['role']),
    token: json['token'] == null ? null : asString(json['token']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'role': role,
  };

  bool get isAdmin => role == 'SYS_ADMIN' || role == 'COURSE_ADMIN';
  bool get isOps => role == 'OPS' || role == 'SYS_ADMIN';
}

class LoginResponse {
  final String token;
  final User user;

  const LoginResponse({required this.token, required this.user});

  factory LoginResponse.fromJson(Map<String, dynamic> json) => LoginResponse(
    token: asString(json['token']),
    user: User.fromJson(asMap(json['user'])),
  );
}

class PageData<T> {
  final int total;
  final int pageNum;
  final int pageSize;
  final List<T> records;

  const PageData({
    required this.total,
    required this.pageNum,
    required this.pageSize,
    required this.records,
  });

  factory PageData.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final records = asList(json['records'])
        .map((item) => itemFromJson(asMap(item)))
        .toList();
    return PageData(
      total: asInt(json['total']),
      pageNum: asInt(json['pageNum']),
      pageSize: asInt(json['pageSize']),
      records: records,
    );
  }

  bool get isEmpty => records.isEmpty;
}

class FileRecord {
  final int id;
  final int userId;
  final String originalName;
  final String ext;
  final String mime;
  final int size;
  final String status;
  final String? expireAt;
  final String? createdAt;

  const FileRecord({
    required this.id,
    required this.userId,
    required this.originalName,
    required this.ext,
    required this.mime,
    required this.size,
    required this.status,
    this.expireAt,
    this.createdAt,
  });

  factory FileRecord.fromJson(Map<String, dynamic> json) => FileRecord(
    id: asInt(json['id']),
    userId: asInt(json['userId']),
    originalName: asString(json['originalName']),
    ext: asString(json['ext']),
    mime: asString(json['mime']),
    size: asInt(json['size']),
    status: asString(json['status']),
    expireAt: json['expireAt'] == null ? null : asString(json['expireAt']),
    createdAt: json['createdAt'] == null ? null : asString(json['createdAt']),
  );
}

class UploadResponse {
  final int fileId;
  final String originalName;
  final String ext;
  final int size;
  final List<String> recommendedFormats;
  final int remainingQuota;

  const UploadResponse({
    required this.fileId,
    required this.originalName,
    required this.ext,
    required this.size,
    required this.recommendedFormats,
    required this.remainingQuota,
  });

  factory UploadResponse.fromJson(Map<String, dynamic> json) => UploadResponse(
    fileId: asInt(json['fileId']),
    originalName: asString(json['originalName']),
    ext: asString(json['ext']),
    size: asInt(json['size']),
    recommendedFormats: asList(json['recommendedFormats'])
        .map((item) => item.toString())
        .toList(),
    remainingQuota: asInt(json['remainingQuota']),
  );
}

class ConvertTask {
  final int id;
  final int sourceFileId;
  final int? batchId;
  final String? batchName;
  final String sourceFileName;
  final String targetFormat;
  final dynamic params;
  final String status;
  final String statusDesc;
  final int priority;
  final String? errorMsg;
  final int retryCount;
  final String? createdAt;
  final String? finishedAt;
  final String? downloadToken;
  final String? diagnosis;

  const ConvertTask({
    required this.id,
    required this.sourceFileId,
    this.batchId,
    this.batchName,
    required this.sourceFileName,
    required this.targetFormat,
    required this.params,
    required this.status,
    required this.statusDesc,
    required this.priority,
    required this.retryCount,
    this.errorMsg,
    this.createdAt,
    this.finishedAt,
    this.downloadToken,
    this.diagnosis,
  });

  factory ConvertTask.fromJson(Map<String, dynamic> json) => ConvertTask(
    id: asInt(json['id']),
    sourceFileId: asInt(json['sourceFileId']),
    batchId: json['batchId'] == null ? null : asInt(json['batchId']),
    batchName: json['batchName'] == null ? null : asString(json['batchName']),
    sourceFileName: asString(json['sourceFileName']),
    targetFormat: asString(json['targetFormat']),
    params: json['params'],
    status: asString(json['status']),
    statusDesc: asString(json['statusDesc']),
    priority: asInt(json['priority']),
    errorMsg: json['errorMsg'] == null ? null : asString(json['errorMsg']),
    retryCount: asInt(json['retryCount']),
    createdAt: json['createdAt'] == null ? null : asString(json['createdAt']),
    finishedAt: json['finishedAt'] == null ? null : asString(json['finishedAt']),
    downloadToken:
        json['downloadToken'] == null ? null : asString(json['downloadToken']),
    diagnosis: json['diagnosis'] == null ? null : asString(json['diagnosis']),
  );

  bool get isTerminal => const [
    'SUCCESS',
    'FAILED',
    'DOWNLOADED',
    'EXPIRED',
    'DELETED',
    'CANCELLED',
    'VALIDATION_FAILED',
  ].contains(status);

  bool get canDownload => status == 'SUCCESS' || status == 'DOWNLOADED';
}

class FormatTemplate {
  final int id;
  final String sourceExt;
  final String targetExt;
  final String engine;
  final dynamic paramsSchema;
  final int enabled;
  final String? createdAt;

  const FormatTemplate({
    required this.id,
    required this.sourceExt,
    required this.targetExt,
    required this.engine,
    required this.paramsSchema,
    required this.enabled,
    this.createdAt,
  });

  factory FormatTemplate.fromJson(Map<String, dynamic> json) => FormatTemplate(
    id: asInt(json['id']),
    sourceExt: asString(json['sourceExt']),
    targetExt: asString(json['targetExt']),
    engine: asString(json['engine']),
    paramsSchema: json['paramsSchema'],
    enabled: asInt(json['enabled']),
    createdAt: json['createdAt'] == null ? null : asString(json['createdAt']),
  );

  bool get enabledBool => enabled == 1;
}

class Feedback {
  final int id;
  final int taskId;
  final int userId;
  final int rating;
  final String comment;
  final String? createdAt;

  const Feedback({
    required this.id,
    required this.taskId,
    required this.userId,
    required this.rating,
    required this.comment,
    this.createdAt,
  });

  factory Feedback.fromJson(Map<String, dynamic> json) => Feedback(
    id: asInt(json['id']),
    taskId: asInt(json['taskId']),
    userId: asInt(json['userId']),
    rating: asInt(json['rating']),
    comment: asString(json['comment']),
    createdAt: json['createdAt'] == null ? null : asString(json['createdAt']),
  );
}

class AppNotification {
  final int id;
  final int userId;
  final int? taskId;
  final String type;
  final String content;
  final int readFlag;
  final String? createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.content,
    required this.readFlag,
    this.taskId,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: asInt(json['id']),
        userId: asInt(json['userId']),
        taskId: json['taskId'] == null ? null : asInt(json['taskId']),
        type: asString(json['type']),
        content: asString(json['content']),
        readFlag: asInt(json['readFlag']),
        createdAt: json['createdAt'] == null
            ? null
            : asString(json['createdAt']),
      );

  bool get isRead => readFlag == 1;
}

class RecommendResponse {
  final int fileId;
  final String sourceExt;
  final List<String> recommendedFormats;
  final String reason;
  final String provider;

  const RecommendResponse({
    required this.fileId,
    required this.sourceExt,
    required this.recommendedFormats,
    required this.reason,
    required this.provider,
  });

  factory RecommendResponse.fromJson(Map<String, dynamic> json) =>
      RecommendResponse(
        fileId: asInt(json['fileId']),
        sourceExt: asString(json['sourceExt']),
        recommendedFormats: asList(json['recommendedFormats'])
            .map((item) => item.toString())
            .toList(),
        reason: asString(json['reason']),
        provider: asString(json['provider']),
      );
}

class UserAdmin {
  final int id;
  final String username;
  final String role;
  final int quota;
  final int enabled;
  final String? createdAt;

  const UserAdmin({
    required this.id,
    required this.username,
    required this.role,
    required this.quota,
    required this.enabled,
    this.createdAt,
  });

  factory UserAdmin.fromJson(Map<String, dynamic> json) => UserAdmin(
    id: asInt(json['id']),
    username: asString(json['username']),
    role: asString(json['role']),
    quota: asInt(json['quota']),
    enabled: asInt(json['enabled']),
    createdAt: json['createdAt'] == null ? null : asString(json['createdAt']),
  );

  bool get enabledBool => enabled == 1;
}

class SystemLimits {
  final int globalMax;
  final int memberMax;
  final int roleLimit;
  final int running;
  final int queued;
  final int redline;

  const SystemLimits({
    required this.globalMax,
    required this.memberMax,
    required this.roleLimit,
    required this.running,
    required this.queued,
    required this.redline,
  });

  factory SystemLimits.fromJson(Map<String, dynamic> json) => SystemLimits(
    globalMax: asInt(json['globalMax']),
    memberMax: asInt(json['memberMax']),
    roleLimit: asInt(json['roleLimit']),
    running: asInt(json['running']),
    queued: asInt(json['queued']),
    redline: asInt(json['redline']),
  );
}

class FormatOption {
  final String sourceExt;
  final String targetExt;
  final String engine;
  final String category;
  final dynamic paramsSchema;
  final bool available;

  const FormatOption({
    required this.sourceExt,
    required this.targetExt,
    required this.engine,
    required this.category,
    required this.available,
    this.paramsSchema,
  });

  factory FormatOption.fromJson(Map<String, dynamic> json) => FormatOption(
    sourceExt: asString(json['sourceExt']),
    targetExt: asString(json['targetExt']),
    engine: asString(json['engine']),
    category: asString(json['category']),
    paramsSchema: json['paramsSchema'],
    available: asBool(json['available']),
  );
}

class FormatCatalog {
  final int total;
  final List<FormatOption> formats;
  final Map<String, List<FormatOption>> grouped;

  const FormatCatalog({
    required this.total,
    required this.formats,
    required this.grouped,
  });

  factory FormatCatalog.fromJson(Map<String, dynamic> json) {
    final formats = asList(json['formats'])
        .map((item) => FormatOption.fromJson(asMap(item)))
        .toList();
    final grouped = <String, List<FormatOption>>{};
    asMap(json['grouped']).forEach((category, value) {
      grouped[category] = asList(value)
          .map((item) => FormatOption.fromJson(asMap(item)))
          .toList();
    });
    if (grouped.isEmpty) {
      for (final option in formats) {
        grouped.putIfAbsent(option.category, () => []).add(option);
      }
    }
    return FormatCatalog(
      total: asInt(json['total'], formats.length),
      formats: formats,
      grouped: grouped,
    );
  }
}



class FormatPreferences {
  final bool jpgJpeg;
  final bool docDocx;
  final bool pptPptx;
  final bool tifTiff;

  const FormatPreferences({
    this.jpgJpeg = false,
    this.docDocx = false,
    this.pptPptx = false,
    this.tifTiff = false,
  });

  factory FormatPreferences.fromJson(Map<String, dynamic> json) =>
      FormatPreferences(
        jpgJpeg: asBool(json['jpgJpeg']),
        docDocx: asBool(json['docDocx']),
        pptPptx: asBool(json['pptPptx']),
        tifTiff: asBool(json['tifTiff']),
      );

  Map<String, dynamic> toJson() => {
        'jpgJpeg': jpgJpeg,
        'docDocx': docDocx,
        'pptPptx': pptPptx,
        'tifTiff': tifTiff,
      };

  bool enabledForGroup(String key) => switch (key) {
        'jpgJpeg' => jpgJpeg,
        'docDocx' => docDocx,
        'pptPptx' => pptPptx,
        'tifTiff' => tifTiff,
        _ => false,
      };

  FormatPreferences withGroup(String key, bool value) => FormatPreferences(
        jpgJpeg: key == 'jpgJpeg' ? value : jpgJpeg,
        docDocx: key == 'docDocx' ? value : docDocx,
        pptPptx: key == 'pptPptx' ? value : pptPptx,
        tifTiff: key == 'tifTiff' ? value : tifTiff,
      );

  static const defaults = FormatPreferences();
}

const Map<String, List<String>> formatEquivalenceGroups = {
  'jpgJpeg': ['jpg', 'jpeg'],
  'docDocx': ['doc', 'docx'],
  'pptPptx': ['ppt', 'pptx'],
  'tifTiff': ['tif', 'tiff'],
};

const Map<String, String> formatPreferenceGroupLabels = {
  'jpgJpeg': 'jpg=jpeg',
  'docDocx': 'doc=docx',
  'pptPptx': 'ppt=pptx',
  'tifTiff': 'tif=tiff',
};

class BatchItemResult {
  final String? clientItemId;
  final bool success;
  final int? taskId;
  final String? status;
  final int? errorCode;
  final String? errorCodeName;
  final String? message;

  const BatchItemResult({
    this.clientItemId,
    required this.success,
    this.taskId,
    this.status,
    this.errorCode,
    this.errorCodeName,
    this.message,
  });

  factory BatchItemResult.fromJson(Map<String, dynamic> json) =>
      BatchItemResult(
        clientItemId: json['clientItemId'] as String?,
        success: asBool(json['success']),
        taskId: json['taskId'] == null ? null : asInt(json['taskId']),
        status: json['status'] as String?,
        errorCode: json['errorCode'] == null ? null : asInt(json['errorCode']),
        errorCodeName: json['errorCodeName'] as String?,
        message: json['message'] as String?,
      );
}

class BatchCreateResult {
  final int? batchId;
  final String? name;
  final String status;
  final int total;
  final int created;
  final int failed;
  final List<BatchItemResult> items;

  const BatchCreateResult({
    required this.batchId,
    required this.name,
    required this.status,
    required this.total,
    required this.created,
    required this.failed,
    required this.items,
  });

  factory BatchCreateResult.fromJson(Map<String, dynamic> json) =>
      BatchCreateResult(
        batchId: json['batchId'] == null ? null : asInt(json['batchId']),
        name: json['name'] as String?,
        status: asString(json['status']),
        total: asInt(json['total']),
        created: asInt(json['created']),
        failed: asInt(json['failed']),
        items: asList(json['items'])
            .map((item) => BatchItemResult.fromJson(asMap(item)))
            .toList(),
      );

  static BatchCreateResult? tryParse(dynamic data) {
    if (data is Map<String, dynamic>) return BatchCreateResult.fromJson(data);
    if (data is Map) {
      return BatchCreateResult.fromJson(Map<String, dynamic>.from(data));
    }
    return null;
  }

  bool get hasQueueFull => items.any(
    (item) => !item.success && item.errorCode == 1012,
  );

  bool get allQueueFull =>
      created == 0 &&
      items.isNotEmpty &&
      items.every((item) => !item.success && item.errorCode == 1012);
}

class AuditLogEntry {
  final int id;
  final int? userId;
  final String action;
  final String target;
  final String ip;
  final String detail;
  final String? createdAt;

  const AuditLogEntry({
    required this.id,
    required this.action,
    required this.target,
    required this.ip,
    required this.detail,
    this.userId,
    this.createdAt,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) => AuditLogEntry(
    id: asInt(json['id']),
    userId: json['userId'] == null ? null : asInt(json['userId']),
    action: asString(json['action']),
    target: asString(json['target']),
    ip: asString(json['ip']),
    detail: asString(json['detail']),
    createdAt: json['createdAt'] == null ? null : asString(json['createdAt']),
  );
}
