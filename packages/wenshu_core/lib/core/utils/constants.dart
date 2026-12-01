import 'package:material_ui/material_ui.dart';

const String appName = '文枢';
const String appVersion = '1.0.0';

/// P1-B 下载入口：为空时 DownloadsScreen 隐藏外链，只显示“安装包尚未发布”。
/// 构建配置：--dart-define=DOWNLOADS_RELEASES_URL=https://github.com/.../releases
const String downloadsReleasesUrl = String.fromEnvironment(
  'DOWNLOADS_RELEASES_URL',
  defaultValue: '',
);
const int maxUploadBytes = 200 * 1024 * 1024;
const int guestBatchMaxFiles = 100;
const int guestBatchMaxTotalBytes = 200 * 1024 * 1024;
const int memberBatchMaxTotalBytes = 500 * 1024 * 1024;

// 与后端 campus.file.allowed-extensions 保持一致；目标格式仍由上传后 /formats 推荐动态决定
const List<String> allowedExtensions = [
  'doc', 'docx', 'ppt', 'pptx', 'pdf', 'pages', 'caj', 'djvu', 'djv',
  'flac', 'wav', 'm4a', 'mp3', 'ogg', 'ncm',
  'png', 'jpg', 'jpeg', 'heic', 'heif', 'webp', 'bmp', 'tiff',
  'm4s', 'mov', 'hevc', 'mkv', 'avi', 'mp4',
  'srt', 'vtt', 'ass', 'ssa',
];

const Map<String, String> roleLabels = {
  'GUEST': '访客',
  'STUDENT': '学生',
  'TEACHER': '教师/助教',
  'COURSE_ADMIN': '课程管理员/教务',
  'OPS': '系统运维',
  'SYS_ADMIN': '系统管理员',
};

const Map<String, String> taskStatusLabels = {
  'PENDING_VALIDATE': '待校验',
  'VALIDATION_FAILED': '校验失败',
  'QUEUED': '排队中',
  'CONVERTING': '转换中',
  'QC': '质检中',
  'SUCCESS': '成功',
  'FAILED': '失败',
  'RETRYABLE': '可重试',
  'DOWNLOADED': '已下载',
  'EXPIRED': '已过期',
  'DELETED': '已删除',
  'CANCELLED': '已取消',
};

const Map<String, Color> taskStatusColors = {
  'PENDING_VALIDATE': Color(0xFF9E9E9E),
  'VALIDATION_FAILED': Color(0xFFE53935),
  'QUEUED': Color(0xFFFB8C00),
  'CONVERTING': Color(0xFF1E88E5),
  'QC': Color(0xFF5E35B1),
  'SUCCESS': Color(0xFF43A047),
  'FAILED': Color(0xFFE53935),
  'RETRYABLE': Color(0xFFF9A825),
  'DOWNLOADED': Color(0xFF00897B),
  'EXPIRED': Color(0xFF757575),
  'DELETED': Color(0xFF757575),
  'CANCELLED': Color(0xFF757575),
};

const Map<String, String> formatCategoryLabels = {
  'document': '文档',
  'audio': '音频',
  'image': '图片',
  'video': '视频',
  'subtitle': '字幕',
  'ocr': 'OCR',
};

const List<String> formatCategoryOrder = [
  'document',
  'audio',
  'image',
  'video',
  'subtitle',
  'ocr',
];

const Map<String, String> notificationTypeLabels = {
  'TASK_SUCCESS': '转换成功',
  'TASK_FAILED': '转换失败',
  'TASK_DOWNLOADED': '文件已下载',
  'SYSTEM': '系统通知',
};

const Map<String, List<String>> targetFormatsByExt = {
  'doc': ['pdf'],
  'docx': ['pdf'],
  'ppt': ['pdf'],
  'pptx': ['pdf'],
  'flac': ['mp3'],
  'wav': ['mp3'],
  'm4a': ['mp3'],
  'png': ['webp'],
  'jpg': ['webp'],
  'jpeg': ['webp'],
};

Map<String, Map<String, dynamic>> paramSchemaFor(String? target) {
  switch (target) {
    case 'mp3':
      return {
        'bitrate': {
          'type': 'enum',
          'default': '192k',
          'enum': ['128k', '192k', '256k', '320k'],
          'label': '码率',
        },
      };
    case 'webp':
      return {
        'quality': {
          'type': 'integer',
          'default': 80,
          'min': 10,
          'max': 100,
          'label': '图片质量',
        },
      };
    case 'pdf':
      return {
        'clarity': {
          'type': 'enum',
          'default': 'standard',
          'enum': ['low', 'standard', 'high'],
          'label': '清晰度',
        },
      };
    default:
      return {};
  }
}

Map<String, dynamic> defaultParamsFor(String? target) {
  final schema = paramSchemaFor(target);
  return schema.map((key, value) => MapEntry(key, value['default']));
}

String extOf(String? name) {
  if (name == null) return '';
  final index = name.lastIndexOf('.');
  if (index < 0 || index == name.length - 1) return '';
  return name.substring(index + 1).toLowerCase();
}

const List<String> pendingCategoryOrder = [
  'document',
  'audio',
  'image',
  'video',
  'subtitle',
  'other',
  'invalid',
];

String pendingCategoryForExt(String ext) {
  switch (ext) {
    case 'doc':
    case 'docx':
    case 'ppt':
    case 'pptx':
    case 'pdf':
    case 'pages':
    case 'caj':
    case 'djvu':
    case 'djv':
      return 'document';
    case 'flac':
    case 'wav':
    case 'm4a':
    case 'mp3':
    case 'ogg':
    case 'ncm':
      return 'audio';
    case 'png':
    case 'jpg':
    case 'jpeg':
    case 'heic':
    case 'heif':
    case 'webp':
    case 'bmp':
    case 'tiff':
      return 'image';
    case 'm4s':
    case 'mov':
    case 'hevc':
    case 'mkv':
    case 'avi':
    case 'mp4':
      return 'video';
    case 'srt':
    case 'vtt':
    case 'ass':
    case 'ssa':
      return 'subtitle';
    default:
      return allowedExtensions.contains(ext) ? 'other' : 'invalid';
  }
}

String pendingCategoryLabel(String category) {
  if (category == 'invalid') return '非法格式';
  if (category == 'other') return '其他';
  return formatCategoryLabels[category] ?? category;
}
