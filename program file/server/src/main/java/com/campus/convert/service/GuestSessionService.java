package com.campus.convert.service;

import com.campus.convert.domain.entity.User;
import com.campus.convert.security.LoginUser;

/**
 * 访客会话：免登录使用、10 分钟暂存注销、恢复、合并、清理。
 */
public interface GuestSessionService {

    LoginUser createGuest();

    /**
     * 每次访客请求触达：ACTIVE 刷新活跃时间；PENDING_DELETE 恢复为 ACTIVE。
     */
    void touch(Long sessionId, Long userId);

    void logout(Long sessionId);

    void logoutByToken(String token);

    /**
     * 登录/注册时把访客任务与产物转移到会员账号；失败抛出，访客数据保留。
     */
    void mergeToUserFromToken(String guestToken, User member);

    /**
     * 每小时兜底：每个访客保留最近 N 条任务，删除超过 24h 的任务/文件。
     */
    void cleanupData();

    /**
     * 处理超过 10 分钟的待注销会话：先取消任务，再删文件/产物/令牌/通知，最后删身份。
     */
    int processPendingDeletions();
}
