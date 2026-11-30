package com.campus.convert.controller;

import com.campus.convert.common.BaseContext;
import com.campus.convert.common.Result;
import com.campus.convert.config.ConversionConcurrencyLimiter;
import com.campus.convert.queue.TaskQueue;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.LinkedHashMap;
import java.util.Map;

@Tag(name = "系统限制")
@RestController
@RequestMapping("/system")
@RequiredArgsConstructor
public class SystemController {

    private final ConversionConcurrencyLimiter limiter;
    private final TaskQueue taskQueue;

    @Value("${campus.queue.redline:200}")
    private int queueRedline;

    @Operation(summary = "当前并发/队列限制（客户端展示）")
    @GetMapping("/limits")
    public Result<Map<String, Object>> limits() {
        String role = BaseContext.getUserRole();
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("globalMax", limiter.globalMax());
        data.put("memberMax", limiter.memberMax());
        data.put("roleLimit", limiter.roleLimit(role));
        data.put("running", limiter.running());
        data.put("queued", taskQueue.queuedCount());
        data.put("redline", queueRedline);
        return Result.ok(data);
    }
}
