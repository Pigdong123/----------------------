package com.campus.convert.service;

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
import com.campus.convert.service.impl.GuestSessionServiceImpl;
import com.campus.convert.storage.StorageService;
import io.jsonwebtoken.Claims;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InOrder;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class GuestSessionServiceImplTest {

    @Mock private UserMapper userMapper;
    @Mock private GuestSessionMapper guestSessionMapper;
    @Mock private ConvertTaskMapper convertTaskMapper;
    @Mock private FileRecordMapper fileRecordMapper;
    @Mock private NotificationMapper notificationMapper;
    @Mock private FeedbackMapper feedbackMapper;
    @Mock private StorageService storageService;
    @Mock private DownloadTokenStore downloadTokenStore;
    @Mock private JwtUtil jwtUtil;
    @Mock private PasswordEncoder passwordEncoder;
    @InjectMocks private GuestSessionServiceImpl service;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(service, "recentLimit", 20);
        ReflectionTestUtils.setField(service, "dataTtlHours", 24);
        ReflectionTestUtils.setField(service, "pendingDeleteMinutes", 10);
    }

    @Test
    void cleanupKeepsRecentTwentyAndDropsExpired() {
        GuestSession session = new GuestSession();
        session.setId(1L);
        session.setUserId(9L);
        when(guestSessionMapper.selectAliveSessions()).thenReturn(List.of(session));

        List<ConvertTask> tasks = new ArrayList<>();
        for (int i = 1; i <= 21; i++) {
            ConvertTask task = new ConvertTask();
            task.setId((long) i);
            task.setUserId(9L);
            task.setCreatedAt(LocalDateTime.now());
            tasks.add(task);
        }
        tasks.get(0).setCreatedAt(LocalDateTime.now().minusHours(25));
        when(convertTaskMapper.selectList(any())).thenReturn(tasks);

        service.cleanupData();

        verify(convertTaskMapper).deleteById(1L);
        verify(convertTaskMapper).deleteById(21L);
        verify(convertTaskMapper, never()).deleteById(2L);
    }

    @Test
    void pendingDeletionCancelsBeforeDeletingFilesAndIdentity() {
        GuestSession session = new GuestSession();
        session.setId(2L);
        session.setUserId(9L);
        when(guestSessionMapper.selectPendingBefore(any())).thenReturn(List.of(session));

        ConvertTask task = new ConvertTask();
        task.setId(5L);
        task.setUserId(9L);
        task.setSourceFileId(100L);
        task.setResultFileId(101L);
        when(convertTaskMapper.selectList(any())).thenReturn(List.of(task));

        FileRecord source = new FileRecord();
        source.setId(100L);
        source.setStoragePath("/tmp/source.png");
        FileRecord result = new FileRecord();
        result.setId(101L);
        result.setStoragePath("/tmp/result.webp");
        when(fileRecordMapper.selectById(100L)).thenReturn(source);
        when(fileRecordMapper.selectById(101L)).thenReturn(result);

        int deleted = service.processPendingDeletions();

        assertEquals(1, deleted);
        InOrder order = inOrder(convertTaskMapper, fileRecordMapper, userMapper, guestSessionMapper);
        order.verify(convertTaskMapper).cancelActiveByUser(9L);
        order.verify(convertTaskMapper).deleteById(5L);
        order.verify(userMapper).deleteById(9L);
        order.verify(guestSessionMapper).deleteById(2L);
        verify(storageService).delete("/tmp/source.png");
        verify(storageService).delete("/tmp/result.webp");
        verify(downloadTokenStore).revokeByUser(9L);
    }

    @Test
    void mergeFailureKeepsGuestData() {
        Claims claims = org.mockito.Mockito.mock(Claims.class);
        when(jwtUtil.parseToken("guest-token")).thenReturn(claims);
        when(jwtUtil.isGuest(claims)).thenReturn(true);
        when(jwtUtil.getGuestSessionId(claims)).thenReturn(3L);
        when(claims.getId()).thenReturn("jti-3");

        GuestSession session = new GuestSession();
        session.setId(3L);
        session.setUserId(9L);
        session.setTokenId("jti-3");
        session.setStatus(GuestSessionStatus.ACTIVE.name());
        when(guestSessionMapper.selectById(3L)).thenReturn(session);
        when(convertTaskMapper.selectList(any())).thenThrow(new RuntimeException("db failure"));

        User member = new User();
        member.setId(12L);
        member.setRole(RoleEnum.STUDENT.name());

        assertThrows(RuntimeException.class,
                () -> service.mergeToUserFromToken("guest-token", member));

        verify(userMapper, never()).deleteById(9L);
        verify(guestSessionMapper, never()).deleteById(3L);
    }
}
