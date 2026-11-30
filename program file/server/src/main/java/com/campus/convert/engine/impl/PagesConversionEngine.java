package com.campus.convert.engine.impl;

import com.campus.convert.common.BizException;
import com.campus.convert.common.ResultCode;
import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.engine.ConversionEngine;
import com.campus.convert.engine.EngineSupport;
import com.campus.convert.engine.EngineType;
import com.campus.convert.engine.ProcessRunner;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/**
 * Apple Pages 转换引擎：pages → pdf
 * <p>
 * Pages 是闭源格式，LibreOffice 无法解析。这里提供两条路：
 * <ol>
 *   <li>配置了 {@code campus.engine.pages-command} 时，调用外部转换器
 *       （约定 {@code <command> <source> <target>}，例如 macOS Pages 导出脚本或 Aspose.Words）；</li>
 *   <li>未配置时走内置回退：.pages 本质是 zip 包，很多文件内嵌了
 *       {@code QuickLook/Preview.pdf} 预览，直接取出来即得到与 Pages 中看到的版面一致的 PDF。
 *       没有预览的文件会给出明确的提示，而不是静默失败。</li>
 * </ol>
 */
@Component
@Slf4j
public class PagesConversionEngine implements ConversionEngine {

    private static final Set<String> SOURCE_EXTS = Set.of("pages");
    private static final Set<String> TARGET_EXTS = Set.of("pdf");

    /**
     * 外部转换器命令，约定调用方式：{@code <command> <source> <target>}
     */
    @Value("${campus.engine.pages-command:}")
    private String pagesCommand;

    @Value("${campus.engine.task-timeout-minutes:30}")
    private int taskTimeoutMinutes;

    @Override
    public EngineType getType() {
        return EngineType.PAGES;
    }

    @Override
    public boolean supports(String sourceExt, String targetExt) {
        return SOURCE_EXTS.contains(sourceExt.toLowerCase(Locale.ROOT))
                && TARGET_EXTS.contains(targetExt.toLowerCase(Locale.ROOT));
    }

    @Override
    public ConvertTask convert(ConvertTask task, String sourcePath, String targetPath) {
        EngineSupport.ensureParent(targetPath);

        if (pagesCommand != null && !pagesCommand.isBlank()) {
            ProcessRunner.run(List.of(pagesCommand, sourcePath, targetPath),
                    taskTimeoutMinutes, "pages-converter");
            EngineSupport.ensureOutput(targetPath, "pages-converter");
            log.info("Pages 转换完成（外部转换器）: taskId={}", task.getId());
            return task;
        }

        extractPreviewPdf(sourcePath, targetPath);
        EngineSupport.ensureOutput(targetPath, "pages-preview");
        log.info("Pages 预览提取完成: taskId={}", task.getId());
        return task;
    }

    /**
     * 从 .pages（zip）中取出内嵌预览 PDF。
     */
    private void extractPreviewPdf(String sourcePath, String targetPath) {
        try (ZipFile zip = new ZipFile(sourcePath)) {
            ZipEntry preview = zip.stream()
                    .filter(entry -> !entry.isDirectory())
                    .filter(entry -> isPreviewPdf(entry.getName()))
                    .findFirst()
                    .orElse(null);

            if (preview == null) {
                throw new BizException(ResultCode.FORMAT_NOT_SUPPORTED,
                        "该 Pages 文件未内嵌预览 PDF，无法在非 macOS 环境转换；"
                                + "请在 macOS 的 Pages 中「导出为 PDF」，或配置 campus.engine.pages-command");
            }

            try (InputStream in = zip.getInputStream(preview)) {
                Files.copy(in, Paths.get(targetPath), StandardCopyOption.REPLACE_EXISTING);
            }
        } catch (IOException e) {
            throw new BizException(ResultCode.FILE_CORRUPTED, "Pages 文件解析失败: " + e.getMessage());
        }
    }

    private boolean isPreviewPdf(String name) {
        String n = name.toLowerCase(Locale.ROOT).replace('\\', '/');
        return n.equals("quicklook/preview.pdf")
                || n.equals("preview.pdf")
                || n.endsWith("/preview.pdf");
    }

    /**
     * 内置预览提取不依赖外部程序，因此始终可用；文件不含预览时会在转换阶段报错。
     */
    @Override
    public boolean healthCheck() {
        if (pagesCommand != null && !pagesCommand.isBlank()) {
            try {
                ProcessRunner.runAndCapture(List.of(pagesCommand, "--version"), 1, "pages-converter");
                return true;
            } catch (Exception e) {
                log.warn("Pages 转换器健康检查失败: {}", e.getMessage());
                return false;
            }
        }
        return true;
    }

    @Override
    public boolean optional() {
        return true;
    }
}
