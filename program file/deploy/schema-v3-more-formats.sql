-- =====================================================================
-- v3 迁移：补全"能上传但没有任何目标格式"的来源格式
--   pdf / mp3 / ogg / webp / bmp / tiff / avi / mp4
-- 适用：已有库（新库直接用 schema.sql 即可，其中已包含这些行）
-- 幂等：INSERT IGNORE 依赖 format_template 的 uk_src_tgt 唯一键
-- 命令：mysql -u root -p campus_convert < schema-v3-more-formats.sql
-- =====================================================================

USE campus_convert;

INSERT IGNORE INTO format_template (source_ext, target_ext, engine, params_schema, enabled) VALUES
-- PDF 作为源：LibreOffice Draw 导出（仅首页，适合“PDF 转图片插课件”）
('pdf',  'png',   'LIBREOFFICE', NULL, 1),
('pdf',  'jpg',   'LIBREOFFICE', NULL, 1),

-- 图片互转 + 图片转 PDF
('webp', 'png',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('webp', 'jpg',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('webp', 'pdf',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('bmp',  'webp',  'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('bmp',  'jpg',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('bmp',  'png',   'IMAGEMAGICK', NULL, 1),
('tiff', 'jpg',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('tiff', 'png',   'IMAGEMAGICK', NULL, 1),
('tiff', 'webp',  'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('png',  'pdf',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('jpg',  'pdf',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),
('jpeg', 'pdf',   'IMAGEMAGICK', JSON_OBJECT('quality', JSON_OBJECT('type','integer','default',90,'min',10,'max',100)), 1),

-- 音频互转与音轨提取（mp4/mkv 抽音轨）
('mp3',  'wav',   'FFMPEG', NULL, 1),
('mp3',  'flac',  'FFMPEG', NULL, 1),
('ogg',  'mp3',   'FFMPEG', JSON_OBJECT('bitrate', JSON_OBJECT('type','enum','default','192k','enum','["128k","192k","256k","320k"]')), 1),
('ogg',  'wav',   'FFMPEG', NULL, 1),
('mp4',  'mp3',   'FFMPEG', JSON_OBJECT('bitrate', JSON_OBJECT('type','enum','default','192k','enum','["128k","192k","256k","320k"]')), 1),

-- 视频补充：avi 早就支持只是缺模板；mp4 → gif 用于课件动图
('avi',  'mp4',   'FFMPEG', NULL, 1),
('mp4',  'gif',   'FFMPEG', NULL, 1);
