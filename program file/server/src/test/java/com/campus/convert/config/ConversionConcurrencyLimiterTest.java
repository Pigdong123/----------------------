package com.campus.convert.config;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ConversionConcurrencyLimiterTest {

    @Test
    void globalLimitOneAllowsOnlyOneRunningTask() {
        ConversionConcurrencyLimiter limiter = new ConversionConcurrencyLimiter(1, 3);
        assertTrue(limiter.tryAcquire("GUEST"));
        assertFalse(limiter.tryAcquire("STUDENT"));
        assertFalse(limiter.hasCapacity());
        limiter.release("GUEST");
        assertTrue(limiter.hasCapacity());
        assertTrue(limiter.tryAcquire("STUDENT"));
        limiter.release("STUDENT");
    }
}
