-- =====================================================================
-- v4 迁移：LibreOffice 扩展 —— 表格与“文档导出图片/文本”
--   xlsx/xls/ods → pdf      xlsx → csv      csv → xlsx
--   docx → txt / png        pptx → png
-- 适用：已有库；幂等（依赖 uk_src_tgt 唯一键）
-- 命令：mysql -u root -p campus_convert < schema-v4-libreoffice-more.sql
-- 注意：需要 application.yml 的 campus.file.allowed-extensions 含 xlsx/xls/ods/csv
-- =====================================================================

USE campus_convert;

INSERT IGNORE INTO format_template (source_ext, target_ext, engine, params_schema, enabled) VALUES
-- 表格 → PDF（教师最常用：成绩表/课表导出盖章版）
('xlsx', 'pdf', 'LIBREOFFICE', JSON_OBJECT('clarity', JSON_OBJECT('type','enum','default','standard','enum','["low","standard","high"]')), 1),
('xls',  'pdf', 'LIBREOFFICE', JSON_OBJECT('clarity', JSON_OBJECT('type','enum','default','standard','enum','["low","standard","high"]')), 1),
('ods',  'pdf', 'LIBREOFFICE', JSON_OBJECT('clarity', JSON_OBJECT('type','enum','default','standard','enum','["low","standard","high"]')), 1),
-- 表格 ↔ CSV（便于导入教务系统/做数据分析）
('xlsx', 'csv', 'LIBREOFFICE', NULL, 1),
('csv',  'xlsx','LIBREOFFICE', NULL, 1),
('csv',  'pdf', 'LIBREOFFICE', JSON_OBJECT('clarity', JSON_OBJECT('type','enum','default','standard','enum','["low","standard","high"]')), 1),
-- 文档导出纯文本 / 首页图
('docx', 'txt', 'LIBREOFFICE', NULL, 1),
('docx', 'png', 'LIBREOFFICE', NULL, 1),
('pptx', 'png', 'LIBREOFFICE', NULL, 1);
