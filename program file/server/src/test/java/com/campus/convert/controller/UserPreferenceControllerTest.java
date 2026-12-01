package com.campus.convert.controller;

import com.campus.convert.common.BaseContext;
import com.campus.convert.common.BizException;
import com.campus.convert.domain.dto.FormatPreferenceRequest;
import com.campus.convert.domain.dto.FormatPreferenceResponse;
import com.campus.convert.domain.entity.User;
import com.campus.convert.domain.enums.RoleEnum;
import com.campus.convert.mapper.UserMapper;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class UserPreferenceControllerTest {

    private UserMapper userMapper;
    private UserPreferenceController controller;

    @BeforeEach
    void setUp() {
        userMapper = mock(UserMapper.class);
        controller = new UserPreferenceController(userMapper, new ObjectMapper());
        BaseContext.setUserId(7L);
        BaseContext.setUserRole(RoleEnum.STUDENT.name());
    }

    @AfterEach
    void tearDown() {
        BaseContext.clear();
    }

    @Test
    void loggedUserCanReadDefaultsAndSaveJson() {
        User user = new User();
        user.setId(7L);
        when(userMapper.selectById(7L)).thenReturn(user);

        FormatPreferenceResponse defaults = controller.get().getData();
        assertFalse(defaults.isJpgJpeg());

        FormatPreferenceRequest request = new FormatPreferenceRequest();
        request.setJpgJpeg(true);
        controller.save(request);
        assertTrue(user.getPreferenceJson().contains("\"jpgJpeg\":true"));
        verify(userMapper).updateById(user);
    }

    @Test
    void corruptedJsonFallsBackToDefaults() {
        User user = new User();
        user.setId(7L);
        user.setPreferenceJson("not-json");
        when(userMapper.selectById(7L)).thenReturn(user);

        FormatPreferenceResponse response = controller.get().getData();
        assertFalse(response.isDocDocx());
    }

    @Test
    void guestIsRejected() {
        BaseContext.setUserRole(RoleEnum.GUEST.name());
        assertThrows(BizException.class, controller::get);
    }
}
