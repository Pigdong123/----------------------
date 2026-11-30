package com.campus.convert.config;

import com.campus.convert.domain.enums.RoleEnum;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.concurrent.Semaphore;

/**
 * 转换并发限制：全局默认 1，会员预留 3，游客只受全局限制。
 * <p>
 * 服务端强制；调度器只做容量预判，真实抢占在 TaskDispatcher 中完成。
 */
@Component
public class ConversionConcurrencyLimiter {

    private final int globalMax;
    private final int memberMax;
    private final Semaphore global;
    private final Semaphore member;

    public ConversionConcurrencyLimiter(
            @Value("${campus.engine.max-concurrent-tasks:1}") int globalMax,
            @Value("${campus.engine.member-max-concurrent:3}") int memberMax) {
        this.globalMax = Math.max(1, globalMax);
        this.memberMax = Math.max(1, memberMax);
        this.global = new Semaphore(this.globalMax, true);
        this.member = new Semaphore(this.memberMax, true);
    }

    public boolean hasCapacity() {
        return global.availablePermits() > 0;
    }

    public boolean tryAcquire(String role) {
        if (!global.tryAcquire()) {
            return false;
        }
        if (RoleEnum.GUEST.name().equals(role)) {
            return true;
        }
        if (!member.tryAcquire()) {
            global.release();
            return false;
        }
        return true;
    }

    public void release(String role) {
        if (!RoleEnum.GUEST.name().equals(role)) {
            member.release();
        }
        global.release();
    }

    public int running() {
        return globalMax - global.availablePermits();
    }

    public int roleLimit(String role) {
        return RoleEnum.GUEST.name().equals(role) ? globalMax : Math.min(memberMax, globalMax);
    }

    public int globalMax() {
        return globalMax;
    }

    public int memberMax() {
        return memberMax;
    }
}
