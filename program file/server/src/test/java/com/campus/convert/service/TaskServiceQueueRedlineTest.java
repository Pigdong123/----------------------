package com.campus.convert.service;

import com.campus.convert.ai.AiService;
import com.campus.convert.common.BizException;
import com.campus.convert.common.ResultCode;
import com.campus.convert.domain.dto.TaskCreateRequest;
import com.campus.convert.domain.entity.FileRecord;
import com.campus.convert.domain.entity.FormatTemplate;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.mapper.FileRecordMapper;
import com.campus.convert.queue.TaskQueue;
import com.campus.convert.security.DownloadTokenStore;
import com.campus.convert.security.JwtUtil;
import com.campus.convert.service.impl.GuestPriorityService;
import com.campus.convert.service.impl.TaskServiceImpl;
import com.campus.convert.storage.StorageService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class TaskServiceQueueRedlineTest {

    @Mock private ConvertTaskMapper convertTaskMapper;
    @Mock private FileRecordMapper fileRecordMapper;
    @Mock private FormatTemplateService formatTemplateService;
    @Mock private FormatCatalogService formatCatalogService;
    @Mock private QuotaService quotaService;
    @Mock private FileService fileService;
    @Mock private TaskQueue taskQueue;
    @Mock private StorageService storageService;
    @Mock private JwtUtil jwtUtil;
    @Mock private DownloadTokenStore downloadTokenStore;
    @Mock private GuestPriorityService guestPriorityService;
    @Mock private AiService aiService;
    @Mock private ObjectMapper objectMapper;
    @InjectMocks private TaskServiceImpl service;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(service, "queueRedline", 0);
    }

    @Test
    void rejectsWhenQueueReachesRedlineBeforeQuotaConsumption() {
        FileRecord source = new FileRecord();
        source.setId(1L);
        source.setExt("png");
        source.setSize(10L);
        source.setStoragePath("/tmp/source.png");
        when(fileService.getOwned(1L)).thenReturn(source);
        when(storageService.exists("/tmp/source.png")).thenReturn(true);
        when(formatTemplateService.resolve("png", "webp")).thenReturn(new FormatTemplate());
        when(formatCatalogService.isAvailable("png", "webp")).thenReturn(true);
        when(taskQueue.queuedCount()).thenReturn(0L);

        TaskCreateRequest request = new TaskCreateRequest();
        request.setSourceFileId(1L);
        request.setTargetFormat("webp");

        BizException error = assertThrows(BizException.class, () -> service.create(request));
        assertEquals(ResultCode.QUEUE_FULL.getCode(), error.getCode());
        verify(quotaService, never())
                .checkAndConsume(org.mockito.ArgumentMatchers.anyLong());
        verify(convertTaskMapper, never())
                .insert(org.mockito.ArgumentMatchers.any());
    }
}
