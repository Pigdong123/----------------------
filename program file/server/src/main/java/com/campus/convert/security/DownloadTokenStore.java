package com.campus.convert.security;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.util.Set;

/**
 * 下载令牌一次性消费存储（Redis SETNX）。
 * <p>
 * Redis 异常时按“已使用”处理（fail-closed），避免令牌被重放。
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class DownloadTokenStore {

    private static final String KEY_PREFIX = "campus:download:used:";
    private static final String ISSUED_PREFIX = "campus:download:issued:";
    private static final String USER_PREFIX = "campus:download:user:";

    private final StringRedisTemplate redisTemplate;

    @Value("${campus.storage.download-token-ttl-minutes:10}")
    private long defaultTtlMinutes;

    /** 登记已签发令牌，便于访客注销时按用户撤销 */
    public void register(String jti, Long userId) {
        try {
            long ttl = Math.max(1, defaultTtlMinutes);
            redisTemplate.opsForValue().set(ISSUED_PREFIX + jti, String.valueOf(userId),
                    Duration.ofMinutes(ttl));
            String userKey = USER_PREFIX + userId;
            redisTemplate.opsForSet().add(userKey, jti);
            redisTemplate.expire(userKey, Duration.ofMinutes(ttl + 5));
        } catch (Exception e) {
            log.warn("登记下载令牌索引失败, jti={}", jti, e);
        }
    }

    /** 撤销某用户全部下载令牌（注销访客时调用） */
    public void revokeByUser(Long userId) {
        try {
            String userKey = USER_PREFIX + userId;
            Set<String> jtis = redisTemplate.opsForSet().members(userKey);
            if (jtis != null) {
                for (String jti : jtis) {
                    redisTemplate.delete(KEY_PREFIX + jti);
                    redisTemplate.delete(ISSUED_PREFIX + jti);
                }
            }
            redisTemplate.delete(userKey);
        } catch (Exception e) {
            log.warn("撤销用户下载令牌失败, userId={}", userId, e);
        }
    }

    public boolean consume(String jti, long ttlMinutes) {
        try {
            Boolean first = redisTemplate.opsForValue()
                    .setIfAbsent(KEY_PREFIX + jti, "1", Duration.ofMinutes(Math.max(1, ttlMinutes)));
            return Boolean.TRUE.equals(first);
        } catch (Exception e) {
            log.error("下载令牌一次性校验失败, jti={}", jti, e);
            return false;
        }
    }
}
