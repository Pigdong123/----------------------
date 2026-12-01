package com.campus.convert.service;

import com.campus.convert.ai.AiService;
import com.campus.convert.common.BaseContext;
import com.campus.convert.common.BizException;
import com.campus.convert.common.ResultCode;
import com.campus.convert.domain.dto.BatchCreateRequest;
import com.campus.convert.domain.dto.BatchCreateResponse;
import com.campus.convert.domain.dto.BatchItemRequest;
import com.campus.convert.domain.dto.TaskCreateRequest;
import com.campus.convert.domain.dto.TaskResponse;
import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.domain.entity.FileRecord;
import com.campus.convert.domain.entity.TaskBatch;
import com.campus.convert.domain.enums.RoleEnum;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.mapper.FileRecordMapper;
import com.campus.convert.mapper.TaskBatchMapper;
import com.campus.convert.queue.TaskQueue;
import com.campus.convert.security.DownloadTokenStore;
import com.campus.convert.security.JwtUtil;
import com.campus.convert.service.impl.GuestPriorityService;
import com.campus.convert.service.impl.TaskServiceImpl;
import com.campus.convert.storage.StorageService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class TaskServiceBatchTest {

    @Mock private ConvertTaskMapper convertTaskMapper;
    @Mock private FileRecordMapper fileRecordMapper;
    @Mock private TaskBatchMapper taskBatchMapper;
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
    @Spy @InjectMocks private TaskServiceImpl service;

    @BeforeEach
    void setUp() {
        BaseContext.setUserId(7L);
        BaseContext.setUserRole(RoleEnum.GUEST.name());
        ReflectionTestUtils.setField(service, "batchGuestMaxFiles", 100);
        ReflectionTestUtils.setField(service, "batchGuestMaxTotalSize", "200MB");
        ReflectionTestUtils.setField(service, "batchMemberMaxTotalSize", "500MB");
        lenient().doAnswer(invocation -> {
            TaskBatch batch = invocation.getArgument(0);
            batch.setId(10L);
            return 1;
        }).when(taskBatchMapper).insert(any(TaskBatch.class));
    }

    @AfterEach
    void tearDown() {
        BaseContext.clear();
    }

    @Test
    void partialSuccessWritesBatchIdAndKeepsFailedItem() {
        FileRecord source = source(1L, 10L);
        when(fileService.getOwned(1L)).thenReturn(source);
        TaskResponse created = new TaskResponse();
        created.setId(100L);
        created.setStatus("QUEUED");
        doAnswer(invocation -> {
            TaskCreateRequest single = invocation.getArgument(0);
            if ("pdf".equalsIgnoreCase(single.getTargetFormat())) {
                throw new BizException(ResultCode.FORMAT_NOT_SUPPORTED, "不支持");
            }
            return created;
        }).when(service).create(any(TaskCreateRequest.class));
        ConvertTask entity = new ConvertTask();
        entity.setId(100L);
        when(convertTaskMapper.selectById(100L)).thenReturn(entity);

        BatchCreateRequest request = request(item("a", 1L, "webp"), item("b", 1L, "pdf"));
        BatchCreateResponse response = service.createBatch(request);

        assertEquals(10L, response.getBatchId());
        assertEquals("PARTIAL", response.getStatus());
        assertEquals(1, response.getCreated());
        assertEquals(1, response.getFailed());
        assertTrue(response.getItems().get(0).isSuccess());
        assertEquals(10L, entity.getBatchId());
        verify(convertTaskMapper).updateById(entity);
    }

    @Test
    void allFailedDeletesBatchAndReturnsAllFailed() {
        when(fileService.getOwned(1L)).thenReturn(source(1L, 10L));
        doThrow(new BizException(ResultCode.FORMAT_NOT_SUPPORTED, "不支持"))
                .when(service).create(any(TaskCreateRequest.class));

        BatchCreateResponse response = service.createBatch(request(item("a", 1L, "pdf")));

        assertNull(response.getBatchId());
        assertEquals("ALL_FAILED", response.getStatus());
        assertEquals(0, response.getCreated());
        verify(taskBatchMapper).deleteById(10L);
    }

    @Test
    void rejectsNonOwnedFileBeforeCreatingBatch() {
        when(fileService.getOwned(99L))
                .thenThrow(new BizException(ResultCode.FORBIDDEN, "无权访问"));

        BizException error = assertThrows(BizException.class,
                () -> service.createBatch(request(item("a", 99L, "webp"))));

        assertEquals(ResultCode.FORBIDDEN.getCode(), error.getCode());
        verify(taskBatchMapper, never()).insert(any(TaskBatch.class));
    }

    @Test
    void guestFileCountLimitIsEnforced() {
        ReflectionTestUtils.setField(service, "batchGuestMaxFiles", 1);

        BizException error = assertThrows(BizException.class,
                () -> service.createBatch(request(
                        item("a", 1L, "webp"),
                        item("b", 2L, "webp"))));

        assertEquals(ResultCode.BAD_REQUEST.getCode(), error.getCode());
        verify(fileService, never()).getOwned(any(Long.class));
    }

    @Test
    void guestTotalSizeLimitIsEnforced() {
        ReflectionTestUtils.setField(service, "batchGuestMaxTotalSize", "1B");
        when(fileService.getOwned(1L)).thenReturn(source(1L, 2L));

        BizException error = assertThrows(BizException.class,
                () -> service.createBatch(request(item("a", 1L, "webp"))));

        assertEquals(ResultCode.FILE_TOO_LARGE.getCode(), error.getCode());
        verify(taskBatchMapper, never()).insert(any(TaskBatch.class));
    }

    private static FileRecord source(Long id, long size) {
        FileRecord record = new FileRecord();
        record.setId(id);
        record.setSize(size);
        record.setExt("png");
        return record;
    }

    private static BatchItemRequest item(String clientId, Long fileId, String target) {
        BatchItemRequest item = new BatchItemRequest();
        item.setClientItemId(clientId);
        item.setSourceFileId(fileId);
        item.setTargetFormat(target);
        return item;
    }

    private static BatchCreateRequest request(BatchItemRequest... items) {
        BatchCreateRequest request = new BatchCreateRequest();
        request.setName("test");
        request.setItems(List.of(items));
        return request;
    }
}
