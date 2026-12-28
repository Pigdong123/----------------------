package com.campus.convert.service;

import com.campus.convert.common.BaseContext;
import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.domain.entity.FileRecord;
import com.campus.convert.domain.entity.TaskBatch;
import com.campus.convert.domain.enums.RoleEnum;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.mapper.FileRecordMapper;
import com.campus.convert.mapper.TaskBatchMapper;
import com.campus.convert.service.impl.BatchArchiveServiceImpl;
import com.campus.convert.storage.StorageService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Supplier;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class BatchArchiveServiceImplTest {

    @Mock private TaskBatchMapper taskBatchMapper;
    @Mock private ConvertTaskMapper convertTaskMapper;
    @Mock private FileRecordMapper fileRecordMapper;
    @Mock private StorageService storageService;

    private BatchArchiveServiceImpl service;
    private final Map<Long, FileRecord> records = new LinkedHashMap<>();
    private final Map<String, byte[]> physical = new LinkedHashMap<>();
    private final Map<String, Supplier<InputStream>> specialStreams = new LinkedHashMap<>();
    private List<ConvertTask> tasks = List.of();

    @BeforeEach
    void setUp() {
        service = new BatchArchiveServiceImpl(taskBatchMapper, convertTaskMapper, fileRecordMapper, storageService);
        BaseContext.setUserId(7L);
        BaseContext.setUserRole(RoleEnum.GUEST.name());
        records.clear();
        physical.clear();
        specialStreams.clear();
        tasks = List.of();
        lenient().when(convertTaskMapper.selectList(any())).thenAnswer(inv -> tasks);
        lenient().when(fileRecordMapper.selectById(any())).thenAnswer(inv -> records.get(inv.getArgument(0)));
        lenient().when(storageService.exists(any())).thenAnswer(inv -> {
            Object path = inv.getArgument(0);
            return physical.containsKey(path) || specialStreams.containsKey(path);
        });
        lenient().when(storageService.load(any())).thenAnswer(inv -> {
            String path = inv.getArgument(0);
            Supplier<InputStream> special = specialStreams.get(path);
            if (special != null) {
                return special.get();
            }
            byte[] data = physical.get(path);
            if (data == null) {
                throw new IOException("missing " + path);
            }
            return new ByteArrayInputStream(data);
        });
    }

    @AfterEach
    void tearDown() {
        BaseContext.clear();
    }

    private void batch(long id, long owner, String name) {
        TaskBatch batch = new TaskBatch();
        batch.setId(id);
        batch.setUserId(owner);
        batch.setName(name);
        lenient().when(taskBatchMapper.selectById(id)).thenReturn(batch);
    }

    private ConvertTask task(long id, long userId, long batchId, String status, Long resultFileId) {
        ConvertTask task = new ConvertTask();
        task.setId(id);
        task.setUserId(userId);
        task.setBatchId(batchId);
        task.setStatus(status);
        task.setResultFileId(resultFileId);
        return task;
    }

    private void result(long id, long userId, String name, long size, String path) {
        FileRecord record = new FileRecord();
        record.setId(id);
        record.setUserId(userId);
        record.setOriginalName(name);
        record.setSize(size);
        record.setStoragePath(path);
        records.put(id, record);
    }

    private static Map<String, byte[]> unzip(byte[] zipBytes) throws IOException {
        Map<String, byte[]> extracted = new LinkedHashMap<>();
        try (ZipInputStream zin = new ZipInputStream(new ByteArrayInputStream(zipBytes), StandardCharsets.UTF_8)) {
            ZipEntry entry;
            while ((entry = zin.getNextEntry()) != null) {
                extracted.put(entry.getName(), zin.readAllBytes());
            }
        }
        return extracted;
    }

    @Test
    void crossUserBatchIsRejectedAsNotFound() {
        batch(10L, 8L, "other");
        BatchArchiveServiceImpl.ArchiveException error = assertThrows(BatchArchiveServiceImpl.ArchiveException.class,
                () -> service.prepare(10L));
        assertEquals(404, error.getHttpStatus());
        assertEquals("BATCH_NOT_FOUND", error.getErrorCode());
    }

    @Test
    void emptyArchiveWhenNoQualifiedResult() {
        batch(10L, 7L, null);
        tasks = List.of(
                task(1L, 7L, 10L, "FAILED", null),
                task(2L, 7L, 10L, "EXPIRED", 100L));
        result(100L, 7L, "a.pdf", 10, "/data/a.pdf");
        physical.put("/data/a.pdf", "x".getBytes(StandardCharsets.UTF_8));

        BatchArchiveServiceImpl.ArchiveException error = assertThrows(BatchArchiveServiceImpl.ArchiveException.class,
                () -> service.prepare(10L));
        assertEquals(409, error.getHttpStatus());
        assertEquals("ARCHIVE_EMPTY", error.getErrorCode());
    }

    @Test
    void skipsFailedExpiredCancelledMissingRecordAndMissingPhysicalButKeepsSuccessAndDownloaded() throws IOException {
        batch(10L, 7L, "混合批次");
        tasks = List.of(
                task(1L, 7L, 10L, "SUCCESS", 101L),
                task(2L, 7L, 10L, "DOWNLOADED", 102L),
                task(3L, 7L, 10L, "FAILED", 103L),
                task(4L, 7L, 10L, "EXPIRED", 104L),
                task(5L, 7L, 10L, "CANCELLED", 105L),
                task(6L, 7L, 10L, "SUCCESS", 999L), // 记录缺失
                task(7L, 7L, 10L, "SUCCESS", 106L), // 物理文件缺失
                task(8L, 7L, 10L, "SUCCESS", null));
        result(101L, 7L, "a.docx", 3, "/data/a.docx");
        result(102L, 7L, "b.pdf", 4, "/data/b.pdf");
        result(103L, 7L, "c.pdf", 5, "/data/c.pdf");
        result(104L, 7L, "d.pdf", 6, "/data/d.pdf");
        result(105L, 7L, "e.pdf", 7, "/data/e.pdf");
        result(106L, 7L, "f.pdf", 8, "/data/missing.pdf");
        physical.put("/data/a.docx", "AAA".getBytes(StandardCharsets.UTF_8));
        physical.put("/data/b.pdf", "BBBB".getBytes(StandardCharsets.UTF_8));
        physical.put("/data/c.pdf", "CCCCC".getBytes(StandardCharsets.UTF_8));
        physical.put("/data/d.pdf", "DDDDDD".getBytes(StandardCharsets.UTF_8));
        physical.put("/data/e.pdf", "EEEEEEE".getBytes(StandardCharsets.UTF_8));

        BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);
        assertEquals(2, plan.getEntries().size());
        assertEquals(7L, plan.getTotalBytes());
        assertEquals(101L, plan.getEntries().get(0).getFileId());
        assertEquals(102L, plan.getEntries().get(1).getFileId());

        ByteArrayOutputStream out = new ByteArrayOutputStream();
        service.writeZip(plan, out);
        Map<String, byte[]> extracted = unzip(out.toByteArray());
        assertEquals(2, extracted.size());
        assertArrayEquals("AAA".getBytes(StandardCharsets.UTF_8), extracted.get("a.docx"));
        assertArrayEquals("BBBB".getBytes(StandardCharsets.UTF_8), extracted.get("b.pdf"));
    }

    @Test
    void duplicateNamesGetSuffixBeforeExtensionAndUtf8ChineseEntryNames() throws IOException {
        batch(10L, 7L, "设计课作业");
        tasks = List.of(
                task(1L, 7L, 10L, "SUCCESS", 101L),
                task(2L, 7L, 10L, "SUCCESS", 102L),
                task(3L, 7L, 10L, "SUCCESS", 103L));
        result(101L, 7L, "实验报告.docx", 1, "/data/1");
        result(102L, 7L, "实验报告.docx", 2, "/data/2");
        result(103L, 7L, "实验报告.docx", 3, "/data/3");
        physical.put("/data/1", new byte[]{1});
        physical.put("/data/2", new byte[]{2});
        physical.put("/data/3", new byte[]{3});

        BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);
        assertEquals(List.of("实验报告.docx", "实验报告 (1).docx", "实验报告 (2).docx"),
                plan.getEntries().stream().map(BatchArchiveServiceImpl.ArchiveEntry::getEntryName).toList());

        ByteArrayOutputStream out = new ByteArrayOutputStream();
        service.writeZip(plan, out);
        Map<String, byte[]> extracted = unzip(out.toByteArray());
        assertEquals(3, extracted.size());
        assertArrayEquals(new byte[]{2}, extracted.get("实验报告 (1).docx"));
    }

    @Test
    void pathTraversalAndIllegalCharactersAreSanitized() {
        assertEquals("evil.txt", BatchArchiveServiceImpl.sanitizeFileName("../../evil.txt"));
        assertEquals("x.pdf", BatchArchiveServiceImpl.sanitizeFileName("..\\..\\dir\\x.pdf"));
        assertEquals("passwd", BatchArchiveServiceImpl.sanitizeFileName("/etc/passwd"));
        assertEquals("a_b_.txt", BatchArchiveServiceImpl.sanitizeFileName("a:b?.txt"));
        assertEquals("file", BatchArchiveServiceImpl.sanitizeFileName(".."));
        assertEquals("file", BatchArchiveServiceImpl.sanitizeFileName("   "));

        batch(10L, 7L, null);
        tasks = List.of(task(1L, 7L, 10L, "SUCCESS", 101L));
        result(101L, 7L, "../../secret/报告.pdf", 1, "/data/ok");
        physical.put("/data/ok", new byte[]{9});

        BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);
        assertEquals("报告.pdf", plan.getEntries().get(0).getEntryName());
        assertFalse(plan.getEntries().get(0).getEntryName().contains("/"));
        assertFalse(plan.getEntries().get(0).getEntryName().contains(".."));
    }

    @Test
    void guestLimitIs200MbAndMemberLimitIs500Mb() {
        batch(10L, 7L, null);
        long mb = 1024L * 1024L;
        // 游客：201MB 超限
        tasks = List.of(task(1L, 7L, 10L, "SUCCESS", 101L));
        result(101L, 7L, "large.bin", 201 * mb, "/data/large");
        physical.put("/data/large", new byte[]{1});

        BatchArchiveServiceImpl.ArchiveException guestError = assertThrows(
                BatchArchiveServiceImpl.ArchiveException.class, () -> service.prepare(10L));
        assertEquals(413, guestError.getHttpStatus());
        assertEquals("ARCHIVE_TOO_LARGE", guestError.getErrorCode());

        // 登录用户：201MB 允许；501MB 超限
        BaseContext.setUserRole(RoleEnum.STUDENT.name());
        records.clear();
        result(101L, 7L, "large.bin", 201 * mb, "/data/large");
        assertNotNull(service.prepare(10L));

        records.clear();
        result(101L, 7L, "too-large.bin", 501 * mb, "/data/too-large");
        physical.put("/data/too-large", new byte[]{1});
        BatchArchiveServiceImpl.ArchiveException memberError = assertThrows(
                BatchArchiveServiceImpl.ArchiveException.class, () -> service.prepare(10L));
        assertEquals(413, memberError.getHttpStatus());
        assertEquals("ARCHIVE_TOO_LARGE", memberError.getErrorCode());
    }

    @Test
    void overLimitDoesNotWriteAnyZipBytes() {
        batch(10L, 7L, null);
        tasks = List.of(task(1L, 7L, 10L, "SUCCESS", 101L));
        result(101L, 7L, "large.bin", 201L * 1024 * 1024, "/data/large");
        physical.put("/data/large", new byte[]{1});
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        assertThrows(BatchArchiveServiceImpl.ArchiveException.class, () -> {
            BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);
            service.writeZip(plan, out);
        });
        assertEquals(0, out.size());
    }

    @Test
    void archiveIsTrulyUnzippableAndBytesMatchSource() throws IOException {
        batch(10L, 7L, "归档验证");
        tasks = List.of(
                task(1L, 7L, 10L, "SUCCESS", 101L),
                task(2L, 7L, 10L, "DOWNLOADED", 102L));
        byte[] first = new byte[7000];
        byte[] second = "hello 世界\n".repeat(300).getBytes(StandardCharsets.UTF_8);
        for (int i = 0; i < first.length; i++) {
            first[i] = (byte) (i * 31);
        }
        result(101L, 7L, "one.bin", first.length, "/data/one");
        result(102L, 7L, "two.txt", second.length, "/data/two");
        physical.put("/data/one", first);
        physical.put("/data/two", second);

        BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        service.writeZip(plan, out);

        Map<String, byte[]> extracted = unzip(out.toByteArray());
        assertArrayEquals(first, extracted.get("one.bin"));
        assertArrayEquals(second, extracted.get("two.txt"));
        assertEquals(sha256(first), sha256(extracted.get("one.bin")));
        assertEquals(sha256(second), sha256(extracted.get("two.txt")));
    }

    @Test
    void zipIsStreamedIncrementallyWithoutBufferingWholeProduct() throws IOException {
        batch(10L, 7L, "stream");
        tasks = List.of(task(1L, 7L, 10L, "SUCCESS", 101L));
        int total = 2 * 1024 * 1024;
        result(101L, 7L, "big.bin", total, "/data/big");
        AtomicInteger calls = new AtomicInteger();
        ReadCounter counter = new ReadCounter();
        specialStreams.put("/data/big", () -> {
            if (calls.getAndIncrement() == 0) {
                return new ByteArrayInputStream(new byte[0]); // prepare 阶段可读性探测
            }
            return new TrackingInputStream(total, counter);
        });

        BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);
        TrackingOutputStream output = new TrackingOutputStream(counter, total);
        service.writeZip(plan, output);

        assertTrue(counter.bytesRead >= total);
        assertTrue(output.sawIntermediateWrite,
                "期望在读完整个产物前已有 ZIP 数据写出");
        assertTrue(output.writeCount > 0);
    }

    @Test
    void streamFailureThrowsAndNeverPretendsSuccess() throws IOException {
        batch(10L, 7L, "fail");
        tasks = List.of(
                task(1L, 7L, 10L, "SUCCESS", 101L),
                task(2L, 7L, 10L, "SUCCESS", 102L));
        result(101L, 7L, "a.bin", 4, "/data/a");
        result(102L, 7L, "b.bin", 4, "/data/b");
        specialStreams.put("/data/a", () -> new ByteArrayInputStream(new byte[]{1, 2, 3, 4}));
        AtomicInteger bCalls = new AtomicInteger();
        specialStreams.put("/data/b", () -> {
            if (bCalls.getAndIncrement() == 0) {
                return new ByteArrayInputStream(new byte[]{5, 6, 7, 8}); // prepare 阶段探测
            }
            throw new IllegalStateException("disk read failed");
        });
        BatchArchiveServiceImpl.ArchivePlan plan = service.prepare(10L);

        ByteArrayOutputStream out = new ByteArrayOutputStream();
        IOException error = assertThrows(IOException.class, () -> service.writeZip(plan, out));
        assertTrue(error.getMessage().contains("ARCHIVE_STREAM_FAILED"));
        // 不能生成含完整中央目录、可被当成成功归档解压的 ZIP
        boolean completeArchive = false;
        try {
            Map<String, byte[]> extracted = unzip(out.toByteArray());
            completeArchive = extracted.containsKey("a.bin") && extracted.containsKey("b.bin");
        } catch (IOException ignored) {
            completeArchive = false;
        }
        assertFalse(completeArchive);
    }

    private static String sha256(byte[] bytes) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(bytes);
            StringBuilder sb = new StringBuilder();
            for (byte b : digest) {
                sb.append(String.format("%02x", b));
            }
            return sb.toString();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private static class ReadCounter {
        volatile int bytesRead = 0;
    }

    /** 按 4KB 块产出伪随机（不可压缩）数据的输入流，用于观察 ZIP 是否边读边写 */
    private static class TrackingInputStream extends InputStream {
        private final int total;
        private final ReadCounter counter;
        private int rngState = 0x1234567;

        TrackingInputStream(int total, ReadCounter counter) {
            this.total = total;
            this.counter = counter;
        }

        private int nextByte() {
            rngState ^= rngState << 13;
            rngState ^= rngState >>> 17;
            rngState ^= rngState << 5;
            return rngState & 0xFF;
        }

        @Override
        public int read() {
            if (counter.bytesRead >= total) return -1;
            counter.bytesRead++;
            return nextByte();
        }

        @Override
        public int read(byte[] b, int off, int len) {
            if (counter.bytesRead >= total) return -1;
            int n = Math.min(Math.min(len, 4096), total - counter.bytesRead);
            for (int i = 0; i < n; i++) {
                b[off + i] = (byte) nextByte();
            }
            counter.bytesRead += n;
            return n;
        }
    }

    /** 记录在产物尚未读完时是否已有 ZIP 数据写出，用于证明边读边写 */
    private static class TrackingOutputStream extends OutputStream {
        private final ReadCounter counter;
        private final int total;
        long bytesWritten = 0;
        int writeCount = 0;
        boolean sawIntermediateWrite = false;

        TrackingOutputStream(ReadCounter counter, int total) {
            this.counter = counter;
            this.total = total;
        }

        private void record(int written) {
            bytesWritten += written;
            writeCount++;
            if (counter.bytesRead > 0 && counter.bytesRead < total) {
                sawIntermediateWrite = true;
            }
        }

        @Override
        public void write(int b) {
            record(1);
        }

        @Override
        public void write(byte[] b, int off, int len) {
            record(len);
        }
    }
}
