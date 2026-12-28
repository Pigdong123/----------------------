package com.campus.convert.service.impl;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.campus.convert.common.BaseContext;
import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.domain.entity.FileRecord;
import com.campus.convert.domain.entity.TaskBatch;
import com.campus.convert.domain.enums.RoleEnum;
import com.campus.convert.domain.enums.TaskStatusEnum;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.mapper.FileRecordMapper;
import com.campus.convert.mapper.TaskBatchMapper;
import com.campus.convert.storage.StorageService;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.util.unit.DataSize;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

/**
 * 批次产物 ZIP 归档：按需流式生成，不落盘、不持久化、不依赖单任务下载令牌。
 */
@Service
@RequiredArgsConstructor
public class BatchArchiveServiceImpl {

    private final TaskBatchMapper taskBatchMapper;
    private final ConvertTaskMapper convertTaskMapper;
    private final FileRecordMapper fileRecordMapper;
    private final StorageService storageService;

    @Value("${campus.task.archive.guest-max-total-size:200MB}")
    private String guestMaxTotalSize = "200MB";

    @Value("${campus.task.archive.member-max-total-size:500MB}")
    private String memberMaxTotalSize = "500MB";

    public ArchivePlan prepare(Long batchId) {
        Long userId = BaseContext.getUserId();
        if (userId == null) {
            throw ArchiveException.of(401, "UNAUTHORIZED", "请先登录后再下载");
        }
        TaskBatch batch = batchId == null ? null : taskBatchMapper.selectById(batchId);
        // 非本人与非存在统一按 404 处理，避免枚举批次
        if (batch == null || !userId.equals(batch.getUserId())) {
            throw ArchiveException.of(404, "BATCH_NOT_FOUND", "批次不存在或无权访问");
        }
        List<ConvertTask> tasks = convertTaskMapper.selectList(
                Wrappers.<ConvertTask>lambdaQuery()
                        .eq(ConvertTask::getUserId, userId)
                        .eq(ConvertTask::getBatchId, batchId)
                        .orderByDesc(ConvertTask::getCreatedAt)
                        .orderByDesc(ConvertTask::getId));
        List<ArchiveEntry> entries = new ArrayList<>();
        Set<String> usedNames = new HashSet<>();
        long total = 0L;
        for (ConvertTask task : tasks) {
            if (!isDownloadable(task.getStatus())) {
                continue;
            }
            if (task.getResultFileId() == null) {
                continue;
            }
            FileRecord result = fileRecordMapper.selectById(task.getResultFileId());
            if (result == null || !isReadable(result)) {
                continue;
            }
            long size = result.getSize() == null ? 0L : Math.max(0L, result.getSize());
            String baseName = sanitizeFileName(result.getOriginalName());
            String entryName = uniqueName(baseName, usedNames);
            entries.add(new ArchiveEntry(task.getId(), result.getId(), entryName,
                    result.getStoragePath(), size));
            total += size;
        }
        if (entries.isEmpty()) {
            throw ArchiveException.of(409, "ARCHIVE_EMPTY", "该批次暂无可打包的成功产物");
        }
        boolean guest = RoleEnum.GUEST.name().equals(BaseContext.getUserRole());
        long limit = DataSize.parse(guest ? guestMaxTotalSize : memberMaxTotalSize).toBytes();
        if (total > limit) {
            long limitMb = limit / 1024 / 1024;
            throw ArchiveException.of(413, "ARCHIVE_TOO_LARGE",
                    "批次产物总大小超过上限（" + limitMb + "MB）");
        }
        return new ArchivePlan(batch.getId(), archiveName(batch), entries, total);
    }

    /**
     * 直接写入响应流，按条目流式读取源文件，不缓存整包内容。
     * 出错时不 finish/close zip，让外层中止连接，避免输出可被误认为完整归档。
     */
    public void writeZip(ArchivePlan plan, OutputStream out) throws IOException {
        ZipOutputStream zip = new ZipOutputStream(out, StandardCharsets.UTF_8);
        try {
            byte[] buffer = new byte[8192];
            for (ArchiveEntry entry : plan.getEntries()) {
                ZipEntry zipEntry = new ZipEntry(entry.getEntryName());
                zip.putNextEntry(zipEntry);
                try (InputStream in = storageService.load(entry.getStoragePath())) {
                    if (in == null) {
                        throw new IOException("产物输入流为空: " + entry.getStoragePath());
                    }
                    int read;
                    while ((read = in.read(buffer)) != -1) {
                        zip.write(buffer, 0, read);
                    }
                }
                zip.closeEntry();
            }
            zip.finish();
            zip.flush();
            zip.close();
        } catch (IOException | RuntimeException e) {
            IOException failure = e instanceof IOException io
                    ? io : new IOException("归档流写入失败: ARCHIVE_STREAM_FAILED", e);
            throw new IOException("ARCHIVE_STREAM_FAILED: " + failure.getMessage(), failure);
        }
    }

    private boolean isDownloadable(String status) {
        return TaskStatusEnum.SUCCESS.name().equals(status)
                || TaskStatusEnum.DOWNLOADED.name().equals(status);
    }

    private boolean isReadable(FileRecord record) {
        if (record.getStoragePath() == null || record.getStoragePath().isBlank()) {
            return false;
        }
        if (record.getSize() == null || record.getSize() < 0 || !storageService.exists(record.getStoragePath())) {
            return false;
        }
        try (InputStream ignored = storageService.load(record.getStoragePath())) {
            return ignored != null;
        } catch (IOException | RuntimeException e) {
            return false;
        }
    }

    private static String archiveName(TaskBatch batch) {
        String base = StringUtils.hasText(batch.getName())
                ? sanitizeFileName(batch.getName())
                : "batch-" + batch.getId();
        return base + ".zip";
    }

    /**
     * 清洗归档内文件名：去掉路径部分、控制字符与路径穿越；保留原文件名与扩展名。
     */
    public static String sanitizeFileName(String originalName) {
        if (originalName == null) {
            return "file";
        }
        String name = originalName.replace('\\', '/');
        int slash = name.lastIndexOf('/');
        if (slash >= 0) {
            name = name.substring(slash + 1);
        }
        name = name.replaceAll("[\\p{Cntrl}]", "");
        name = name.replaceAll("[:*?\"<>|]", "_");
        while (name.startsWith(".")) {
            name = name.substring(1);
        }
        name = name.trim();
        if (name.isEmpty()) {
            return "file";
        }
        return name;
    }

    static String uniqueName(String candidate, Set<String> usedLowerNames) {
        if (usedLowerNames.add(candidate.toLowerCase(Locale.ROOT))) {
            return candidate;
        }
        int dot = candidate.lastIndexOf('.');
        String base = dot > 0 ? candidate.substring(0, dot) : candidate;
        String ext = dot > 0 ? candidate.substring(dot) : "";
        for (int index = 1; ; index++) {
            String next = base + " (" + index + ")" + ext;
            if (usedLowerNames.add(next.toLowerCase(Locale.ROOT))) {
                return next;
            }
        }
    }

    @Getter
    public static class ArchivePlan {
        private final long batchId;
        private final String archiveFileName;
        private final List<ArchiveEntry> entries;
        private final long totalBytes;

        public ArchivePlan(long batchId, String archiveFileName, List<ArchiveEntry> entries, long totalBytes) {
            this.batchId = batchId;
            this.archiveFileName = archiveFileName;
            this.entries = entries;
            this.totalBytes = totalBytes;
        }
    }

    @Getter
    public static class ArchiveEntry {
        private final Long taskId;
        private final Long fileId;
        private final String entryName;
        private final String storagePath;
        private final long size;

        public ArchiveEntry(Long taskId, Long fileId, String entryName, String storagePath, long size) {
            this.taskId = taskId;
            this.fileId = fileId;
            this.entryName = entryName;
            this.storagePath = storagePath;
            this.size = size;
        }
    }

    @Getter
    public static class ArchiveException extends RuntimeException {
        private final int httpStatus;
        private final int code;
        private final String errorCode;

        private ArchiveException(int httpStatus, String errorCode, String message) {
            super(message);
            this.httpStatus = httpStatus;
            this.code = httpStatus;
            this.errorCode = errorCode;
        }

        public static ArchiveException of(int httpStatus, String errorCode, String message) {
            return new ArchiveException(httpStatus, errorCode, message);
        }
    }
}
