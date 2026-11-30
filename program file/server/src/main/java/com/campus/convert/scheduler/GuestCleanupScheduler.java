package com.campus.convert.scheduler;

import com.campus.convert.service.GuestSessionService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 访客清理：每分钟处理 10 分钟到期的待注销；每小时做 20 条/24h 兜底清理。
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class GuestCleanupScheduler {

    private final GuestSessionService guestSessionService;

    @Scheduled(fixedDelayString = "${campus.guest.pending-scan-ms:60000}")
    public void processPendingDeletions() {
        int count = guestSessionService.processPendingDeletions();
        if (count > 0) {
            log.info("访客待注销处理完成: sessions={}", count);
        }
    }

    @Scheduled(cron = "${campus.guest.cleanup-cron:0 0 * * * *}")
    public void cleanupGuestData() {
        guestSessionService.cleanupData();
    }
}
