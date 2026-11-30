package com.campus.convert.service.impl;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.campus.convert.common.BizException;
import com.campus.convert.common.ResultCode;
import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.domain.entity.FileRecord;
import com.campus.convert.domain.entity.GuestSession;
import com.campus.convert.domain.entity.User;
import com.campus.convert.domain.enums.GuestSessionStatus;
import com.campus.convert.domain.enums.RoleEnum;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.mapper.FeedbackMapper;
import com.campus.convert.mapper.FileRecordMapper;
import com.campus.convert.mapper.GuestSessionMapper;
import com.campus.convert.mapper.NotificationMapper;
import com.campus.convert.mapper.UserMapper;
import com.campus.convert.security.DownloadTokenStore;
import com.campus.convert.security.JwtUtil;
import com.campus.convert.security.LoginUser;
import com.campus.convert.service.GuestSessionService;
import com.campus.convert.storage.StorageService;
import io.jsonwebtoken.Claims;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * 访客会话实现。
 * <p>
 * 关键时序：
 * - 注销：ACTIVE → PENDING_DELETE（暂存 10 分钟）；期间活动可恢复 ACTIVE。
 * - 到期：先取消 QUEUED/CONVERTING，再删源文件/产物/下载令牌/通知，最后删访客身份；
 *   审计日志保留。
 * - 登录合并：转移最近 20 条任务与产物 → 注销访客 → 删除剩余访客数据；
 *   转移失败时抛异常并保留访客数据。
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class GuestSessionServiceImpl implements GuestSessionService {

    private final UserMapper userMapper;
    private final GuestSessionMapper guestSessionMapper;
    private final ConvertTaskMapper convertTaskMapper;
    private final FileRecordMapper fileRecordMapper;
    private final NotificationMapper notificationMapper;
    private final FeedbackMapper feedbackMapper;
    private final StorageService storageService;
    private final DownloadTokenStore downloadTokenStore;
    private final JwtUtil jwtUtil;
    private final PasswordEncoder passwordEncoder;

    @Value("${campus.guest.recent-limit:20}")
    private int recentLimit;

    @Value("${campus.guest.data-ttl-hours:24}")
    private int dataTtlHours;

    @Value("${campus.guest.pending-delete-minutes:10}")
    private int pendingDeleteMinutes;

    @Override
    @Transactional
    public LoginUser createGuest() {
        LocalDateTime now = LocalDateTime.now();
        User user = new User();
        user.setUsername("guest_" + UUID.randomUUID().toString().replace("-", ""));
        user.setPasswordHash(passwordEncoder.encode(UUID.randomUUID().toString()));
        user.setRole(RoleEnum.GUEST.name());
        user.setQuota(0);
        user.setEnabled(1);
        user.setCreatedAt(now);
        user.setUpdatedAt(now);
        user.setDeleted(0);
        userMapper.insert(user);

        GuestSession session = new GuestSession();
        session.setUserId(user.getId());
        session.setTokenId(UUID.randomUUID().toString());
        session.setStatus(GuestSessionStatus.ACTIVE.name());
        session.setCreatedAt(now);
        session.setLastActiveAt(now);
        guestSessionMapper.insert(session);

        String token = jwtUtil.generateGuestToken(user.getId(), session.getId(), session.getTokenId());
        LoginUser loginUser = new LoginUser();
        loginUser.setId(user.getId());
        loginUser.setUsername(user.getUsername());
        loginUser.setRole(user.getRole());
        loginUser.setToken(token);
        return loginUser;
    }

    @Override
    public void touch(Long sessionId, Long userId) {
        GuestSession session = guestSessionMapper.selectById(sessionId);
        if (session == null || session.getUserId() == null || !session.getUserId().equals(userId)) {
            throw new BizException(ResultCode.UNAUTHORIZED, "访客会话不存在");
        }
        if (GuestSessionStatus.DELETED.name().equals(session.getStatus())) {
            throw new BizException(ResultCode.UNAUTHORIZED, "访客会话已注销");
        }
        // 显式 set null：MyBatis-Plus updateById 默认忽略 null 字段
        guestSessionMapper.update(null,
                Wrappers.<GuestSession>lambdaUpdate()
                        .eq(GuestSession::getId, session.getId())
                        .set(GuestSession::getStatus, GuestSessionStatus.ACTIVE.name())
                        .set(GuestSession::getPendingDeleteAt, null)
                        .set(GuestSession::getLastActiveAt, LocalDateTime.now()));
    }

    @Override
    public void logout(Long sessionId) {
        GuestSession session = guestSessionMapper.selectById(sessionId);
        if (session == null || GuestSessionStatus.DELETED.name().equals(session.getStatus())) {
            return;
        }
        session.setStatus(GuestSessionStatus.PENDING_DELETE.name());
        session.setPendingDeleteAt(LocalDateTime.now());
        guestSessionMapper.updateById(session);
    }

    @Override
    public void logoutByToken(String token) {
        if (token == null || token.isBlank()) {
            return;
        }
        Claims claims = jwtUtil.parseToken(token);
        if (!jwtUtil.isGuest(claims)) {
            return;
        }
        GuestSession session = guestSessionMapper.selectById(jwtUtil.getGuestSessionId(claims));
        if (session == null || !session.getTokenId().equals(claims.getId())) {
            return;
        }
        logout(session.getId());
    }

    @Override
    @Transactional
    public void mergeToUserFromToken(String guestToken, User member) {
        if (guestToken == null || guestToken.isBlank()) {
            return;
        }
        Claims claims = jwtUtil.parseToken(guestToken);
        if (!jwtUtil.isGuest(claims)) {
            throw new BizException(ResultCode.UNAUTHORIZED, "访客令牌无效");
        }
        GuestSession session = guestSessionMapper.selectById(jwtUtil.getGuestSessionId(claims));
        if (session == null || !session.getTokenId().equals(claims.getId())
                || GuestSessionStatus.DELETED.name().equals(session.getStatus())) {
            throw new BizException(ResultCode.UNAUTHORIZED, "访客会话已失效");
        }
        mergeGuestData(session, member);
    }

    private void mergeGuestData(GuestSession session, User member) {
        Long guestUserId = session.getUserId();
        List<ConvertTask> tasks = convertTaskMapper.selectList(
                Wrappers.<ConvertTask>lambdaQuery()
                        .eq(ConvertTask::getUserId, guestUserId)
                        .orderByDesc(ConvertTask::getCreatedAt)
                        .last("LIMIT " + recentLimit));

        Set<Long> transferredTaskIds = new HashSet<>();
        for (ConvertTask task : tasks) {
            ConvertTask taskPatch = new ConvertTask();
            taskPatch.setId(task.getId());
            taskPatch.setUserId(member.getId());
            convertTaskMapper.updateById(taskPatch);
            transferredTaskIds.add(task.getId());

            transferFile(task.getSourceFileId(), member.getId());
            transferFile(task.getResultFileId(), member.getId());
        }

        // 严格顺序：转移成功后，注销访客，再删除剩余访客数据
        session.setStatus(GuestSessionStatus.DELETED.name());
        session.setDeletedAt(LocalDateTime.now());
        guestSessionMapper.updateById(session);

        List<ConvertTask> remaining = convertTaskMapper.selectList(
                Wrappers.<ConvertTask>lambdaQuery().eq(ConvertTask::getUserId, guestUserId));
        for (ConvertTask task : remaining) {
            if (!transferredTaskIds.contains(task.getId())) {
                deleteTaskAndFiles(task);
            }
        }
        deleteGuestIdentity(guestUserId, session.getId());
    }

    private void transferFile(Long fileId, Long memberId) {
        if (fileId == null) {
            return;
        }
        FileRecord record = fileRecordMapper.selectById(fileId);
        if (record == null) {
            return;
        }
        record.setUserId(memberId);
        fileRecordMapper.updateById(record);
    }

    @Override
    public void cleanupData() {
        LocalDateTime cutoff = LocalDateTime.now().minusHours(dataTtlHours);
        for (GuestSession session : guestSessionMapper.selectAliveSessions()) {
            if (session.getUserId() == null) {
                continue;
            }
            List<ConvertTask> tasks = convertTaskMapper.selectList(
                    Wrappers.<ConvertTask>lambdaQuery()
                            .eq(ConvertTask::getUserId, session.getUserId())
                            .orderByDesc(ConvertTask::getCreatedAt));
            for (int i = 0; i < tasks.size(); i++) {
                ConvertTask task = tasks.get(i);
                boolean beyondRecent = i >= recentLimit;
                boolean expired = task.getCreatedAt() != null && task.getCreatedAt().isBefore(cutoff);
                if (beyondRecent || expired) {
                    deleteTaskAndFiles(task);
                }
            }
        }
    }

    @Override
    public int processPendingDeletions() {
        LocalDateTime before = LocalDateTime.now().minusMinutes(pendingDeleteMinutes);
        List<GuestSession> sessions = guestSessionMapper.selectPendingBefore(before);
        int deleted = 0;
        for (GuestSession session : sessions) {
            try {
                deleteGuestData(session);
                deleted++;
            } catch (Exception e) {
                log.error("访客到期注销失败: sessionId={}", session.getId(), e);
            }
        }
        return deleted;
    }

    private void deleteGuestData(GuestSession session) {
        Long userId = session.getUserId();
        if (userId == null) {
            guestSessionMapper.deleteById(session.getId());
            return;
        }
        // 1) 先取消排队/运行中任务
        int cancelled = convertTaskMapper.cancelActiveByUser(userId);
        log.info("访客注销顺序 1/4：取消任务 userId={}, cancelled={}", userId, cancelled);
        // 2) 删除任务与源文件/产物
        List<ConvertTask> tasks = convertTaskMapper.selectList(
                Wrappers.<ConvertTask>lambdaQuery().eq(ConvertTask::getUserId, userId));
        for (ConvertTask task : tasks) {
            deleteTaskAndFiles(task);
        }
        log.info("访客注销顺序 2/4：任务/文件已删除 userId={}, tasks={}", userId, tasks.size());
        deleteGuestIdentity(userId, session.getId());
    }

    private void deleteGuestIdentity(Long userId, Long sessionId) {
        // 3) 删除下载令牌、通知、反馈
        downloadTokenStore.revokeByUser(userId);
        notificationMapper.delete(Wrappers.lambdaQuery(com.campus.convert.domain.entity.Notification.class)
                .eq(com.campus.convert.domain.entity.Notification::getUserId, userId));
        feedbackMapper.delete(Wrappers.lambdaQuery(com.campus.convert.domain.entity.Feedback.class)
                .eq(com.campus.convert.domain.entity.Feedback::getUserId, userId));
        log.info("访客注销顺序 3/4：令牌/通知/反馈已删除 userId={}", userId);
        // 4) 删除访客身份与会话；审计日志保留
        userMapper.deleteById(userId);
        if (sessionId != null) {
            guestSessionMapper.deleteById(sessionId);
        }
        log.info("访客注销顺序 4/4：访客身份与会话已删除 userId={}, sessionId={}", userId, sessionId);
    }

    private void deleteTaskAndFiles(ConvertTask task) {
        List<Long> fileIds = new ArrayList<>();
        if (task.getSourceFileId() != null) {
            fileIds.add(task.getSourceFileId());
        }
        if (task.getResultFileId() != null) {
            fileIds.add(task.getResultFileId());
        }
        for (Long fileId : fileIds) {
            FileRecord record = fileRecordMapper.selectById(fileId);
            if (record == null) {
                continue;
            }
            try {
                storageService.delete(record.getStoragePath());
            } catch (Exception e) {
                log.warn("删除访客文件失败: fileId={}", fileId, e);
            }
            fileRecordMapper.deleteById(fileId);
        }
        convertTaskMapper.deleteById(task.getId());
    }
}
