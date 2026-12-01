-- P3-A: 最小批次模型（可重复执行需人工确认）
CREATE TABLE IF NOT EXISTS task_batch (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    name VARCHAR(80) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_batch_user_created (user_id, created_at)
) COMMENT '任务批次';

ALTER TABLE convert_task
    ADD COLUMN batch_id BIGINT NULL COMMENT '任务批次' AFTER source_file_id;

CREATE INDEX idx_batch ON convert_task(batch_id);
