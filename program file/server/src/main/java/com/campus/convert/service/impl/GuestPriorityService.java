package com.campus.convert.service.impl;

import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.queue.TaskQueue;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.util.List;

/**
 * 游客任务优先级：低优先级排队；每次会员任务入队，增加游客被插队计数；
 * 达到阈值后提升为与会员相同优先级，不再被插队。
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class GuestPriorityService {

    private final ConvertTaskMapper convertTaskMapper;
    private final TaskQueue taskQueue;

    @Value("${campus.queue.guest-jump-limit:20}")
    private int jumpLimit;

    public void bumpQueuedGuests() {
        List<ConvertTask> guests = convertTaskMapper.selectQueuedGuestTasks();
        for (ConvertTask task : guests) {
            int jumps = (task.getJumpCount() == null ? 0 : task.getJumpCount()) + 1;
            task.setJumpCount(jumps);
            int priority = task.getPriority() == null ? -1 : task.getPriority();
            boolean boost = jumps >= jumpLimit && priority < 0;
            if (boost) {
                task.setPriority(0);
                // 修改优先级后需要替换 ZSet 元素，先移除旧 member
                taskQueue.cancel(task.getId());
            }
            convertTaskMapper.updateById(task);
            if (boost) {
                taskQueue.enqueue(task);
                log.info("游客任务达到插队上限，提升优先级: taskId={}, jumps={}", task.getId(), jumps);
            }
        }
    }
}
