package com.campus.convert.domain.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.io.Serial;
import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 访客会话：访客令牌不设固定过期，由服务端会话状态控制注销/恢复。
 */
@Data
@TableName("guest_session")
public class GuestSession implements Serializable {

    @Serial
    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;

    /** JWT jti，用于校验令牌与撤销 */
    private String tokenId;

    /** ACTIVE / PENDING_DELETE / DELETED */
    private String status;

    private LocalDateTime createdAt;

    private LocalDateTime lastActiveAt;

    private LocalDateTime pendingDeleteAt;

    private LocalDateTime deletedAt;
}
