-- P3-A: 登录用户格式偏好（游客不写库）
ALTER TABLE sys_user
    ADD COLUMN preference_json TEXT NULL COMMENT '用户格式偏好JSON' AFTER quota;
