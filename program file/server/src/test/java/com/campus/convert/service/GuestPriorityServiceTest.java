package com.campus.convert.service;

import com.campus.convert.domain.entity.ConvertTask;
import com.campus.convert.mapper.ConvertTaskMapper;
import com.campus.convert.queue.TaskQueue;
import com.campus.convert.service.impl.GuestPriorityService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class GuestPriorityServiceTest {

    @Mock
    private ConvertTaskMapper convertTaskMapper;

    @Mock
    private TaskQueue taskQueue;

    @InjectMocks
    private GuestPriorityService service;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(service, "jumpLimit", 20);
    }

    @Test
    void reachesTwentyJumpsAndBoostsPriority() {
        ConvertTask task = new ConvertTask();
        task.setId(1L);
        task.setJumpCount(19);
        task.setPriority(-1);
        when(convertTaskMapper.selectQueuedGuestTasks()).thenReturn(List.of(task));

        service.bumpQueuedGuests();

        assertEquals(0, task.getPriority());
        assertEquals(20, task.getJumpCount());
        verify(taskQueue).cancel(1L);
        verify(taskQueue).enqueue(task);
        verify(convertTaskMapper).updateById(task);
    }

    @Test
    void belowTwentyJumpsDoesNotBoost() {
        ConvertTask task = new ConvertTask();
        task.setId(2L);
        task.setJumpCount(18);
        task.setPriority(-1);
        when(convertTaskMapper.selectQueuedGuestTasks()).thenReturn(List.of(task));

        service.bumpQueuedGuests();

        assertEquals(-1, task.getPriority());
        assertEquals(19, task.getJumpCount());
        verify(taskQueue, never()).cancel(2L);
        verify(taskQueue, never()).enqueue(task);
    }
}
