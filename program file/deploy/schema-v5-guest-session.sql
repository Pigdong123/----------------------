-- v5: 访客会话与游客插队计数（仅用于已有数据卷升级；新库由 schema.sql 初始化）
CREATE TABLE IF NOT EXISTS guest_session (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL COMMENT '访客用户',
    token_id VARCHAR(64) NOT NULL COMMENT 'JWT jti',
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' COMMENT 'ACTIVE/PENDING_DELETE/DELETED',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_active_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    pending_delete_at DATETIME NULL COMMENT '进入待注销时间',
    deleted_at DATETIME NULL,
    UNIQUE KEY uk_guest_token (token_id),
    INDEX idx_guest_user (user_id),
    INDEX idx_guest_pending (status, pending_delete_at)
) COMMENT '访客会话表';

ALTER TABLE convert_task
    ADD COLUMN jump_count INT NOT NULL DEFAULT 0 COMMENT '游客被插队计数' AFTER retry_count;
