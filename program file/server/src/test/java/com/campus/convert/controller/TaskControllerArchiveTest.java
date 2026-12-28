package com.campus.convert.controller;

import com.campus.convert.security.DownloadTokenStore;
import com.campus.convert.security.JwtUtil;
import com.campus.convert.service.AuditLogService;
import com.campus.convert.service.TaskService;
import com.campus.convert.service.impl.BatchArchiveServiceImpl;
import com.campus.convert.storage.StorageService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockHttpServletResponse;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class TaskControllerArchiveTest {

    private BatchArchiveServiceImpl archiveService;
    private AuditLogService auditLogService;
    private TaskController controller;

    @BeforeEach
    void setUp() {
        archiveService = mock(BatchArchiveServiceImpl.class);
        auditLogService = mock(AuditLogService.class);
        controller = new TaskController(
                mock(TaskService.class),
                mock(StorageService.class),
                auditLogService,
                mock(JwtUtil.class),
                mock(DownloadTokenStore.class),
                archiveService,
                new ObjectMapper());
    }

    @Test
    void notFoundReturns404Json() throws Exception {
        when(archiveService.prepare(10L)).thenThrow(
                BatchArchiveServiceImpl.ArchiveException.of(404, "BATCH_NOT_FOUND", "批次不存在或无权访问"));
        MockHttpServletResponse response = new MockHttpServletResponse();

        controller.archiveBatch(10L, response);

        assertEquals(404, response.getStatus());
        assertTrue(response.getContentType().startsWith("application/json"));
        String body = response.getContentAsString(StandardCharsets.UTF_8);
        assertTrue(body.contains("BATCH_NOT_FOUND"));
        assertTrue(body.contains("批次不存在或无权访问"));
        assertFalse(response.getContentAsByteArray().length > 0
                && new String(response.getContentAsByteArray(), 0, 2).equals("PK"));
    }

    @Test
    void emptyArchiveReturns409Json() throws Exception {
        when(archiveService.prepare(10L)).thenThrow(
                BatchArchiveServiceImpl.ArchiveException.of(409, "ARCHIVE_EMPTY", "该批次暂无可打包的成功产物"));
        MockHttpServletResponse response = new MockHttpServletResponse();

        controller.archiveBatch(10L, response);

        assertEquals(409, response.getStatus());
        assertTrue(response.getContentAsString(StandardCharsets.UTF_8).contains("ARCHIVE_EMPTY"));
    }

    @Test
    void tooLargeReturns413JsonAndNoZip() throws Exception {
        when(archiveService.prepare(10L)).thenThrow(
                BatchArchiveServiceImpl.ArchiveException.of(413, "ARCHIVE_TOO_LARGE", "批次产物总大小超过上限（200MB）"));
        MockHttpServletResponse response = new MockHttpServletResponse();

        controller.archiveBatch(10L, response);

        assertEquals(413, response.getStatus());
        String body = response.getContentAsString(StandardCharsets.UTF_8);
        assertTrue(body.contains("ARCHIVE_TOO_LARGE"));
        assertTrue(body.contains("200MB"));
        assertFalse(body.startsWith("PK"));
        verify(auditLogService, never()).record(any(), any(), any());
    }

    @Test
    void successWritesZipHeadersAndAudit() throws Exception {
        BatchArchiveServiceImpl.ArchiveEntry entry = new BatchArchiveServiceImpl.ArchiveEntry(
                1L, 101L, "实验报告.pdf", "/data/out", 4);
        BatchArchiveServiceImpl.ArchivePlan plan = new BatchArchiveServiceImpl.ArchivePlan(
                10L, "设计课作业.zip", List.of(entry), 4);
        byte[] zipBytes = tinyZip("实验报告.pdf", new byte[]{1, 2, 3, 4});
        when(archiveService.prepare(10L)).thenReturn(plan);
        doAnswer(inv -> {
            OutputStream out = inv.getArgument(1);
            out.write(zipBytes);
            out.flush();
            return null;
        }).when(archiveService).writeZip(any(), any());
        MockHttpServletResponse response = new MockHttpServletResponse();

        controller.archiveBatch(10L, response);

        assertEquals(200, response.getStatus());
        assertEquals("application/zip", response.getContentType());
        String disposition = response.getHeader(HttpHeaders.CONTENT_DISPOSITION);
        assertTrue(disposition.contains("filename=\"archive-10.zip\""));
        assertTrue(disposition.contains("filename*=UTF-8''"));
        assertFalse(disposition.contains("+"));
        assertEquals("no-store", response.getHeader(HttpHeaders.CACHE_CONTROL));
        assertTrue(java.util.Arrays.equals(zipBytes, response.getContentAsByteArray()));
        verify(auditLogService).record("DOWNLOAD_BATCH_ARCHIVE", "batch:10", null);
    }

    @Test
    void streamFailureIsPropagatedSoConnectionAborts() throws Exception {
        BatchArchiveServiceImpl.ArchiveEntry entry = new BatchArchiveServiceImpl.ArchiveEntry(
                1L, 101L, "a.pdf", "/data/out", 4);
        BatchArchiveServiceImpl.ArchivePlan plan = new BatchArchiveServiceImpl.ArchivePlan(
                10L, "batch-10.zip", List.of(entry), 4);
        when(archiveService.prepare(10L)).thenReturn(plan);
        doAnswer(inv -> {
            OutputStream out = inv.getArgument(1);
            out.write("partial".getBytes(StandardCharsets.UTF_8));
            throw new IOException("ARCHIVE_STREAM_FAILED: disk read failed");
        }).when(archiveService).writeZip(any(), any());
        MockHttpServletResponse response = new MockHttpServletResponse();

        assertThrows(IOException.class, () -> controller.archiveBatch(10L, response));
        verify(auditLogService, never()).record(any(), any(), any());
        assertFalse(new String(response.getContentAsByteArray(), StandardCharsets.UTF_8).contains("DOWNLOAD_BATCH_ARCHIVE"));
    }

    private static byte[] tinyZip(String name, byte[] content) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (ZipOutputStream zip = new ZipOutputStream(out)) {
            zip.putNextEntry(new ZipEntry(name));
            zip.write(content);
            zip.closeEntry();
        }
        return out.toByteArray();
    }
}
