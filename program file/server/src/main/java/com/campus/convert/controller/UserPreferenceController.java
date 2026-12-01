package com.campus.convert.controller;

import com.campus.convert.common.BaseContext;
import com.campus.convert.common.BizException;
import com.campus.convert.common.Result;
import com.campus.convert.common.ResultCode;
import com.campus.convert.domain.dto.FormatPreferenceRequest;
import com.campus.convert.domain.dto.FormatPreferenceResponse;
import com.campus.convert.domain.entity.User;
import com.campus.convert.domain.enums.RoleEnum;
import com.campus.convert.mapper.UserMapper;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "用户偏好")
@RestController
@RequestMapping("/auth/preferences")
@RequiredArgsConstructor
public class UserPreferenceController {

    private final UserMapper userMapper;
    private final ObjectMapper objectMapper;

    @Operation(summary = "读取同格式设置")
    @GetMapping
    public Result<FormatPreferenceResponse> get() {
        User user = currentUser();
        FormatPreferenceResponse response = parse(user.getPreferenceJson());
        return Result.ok(response);
    }

    @Operation(summary = "保存同格式设置")
    @PutMapping
    public Result<FormatPreferenceResponse> save(@RequestBody FormatPreferenceRequest request) {
        User user = currentUser();
        FormatPreferenceResponse response = new FormatPreferenceResponse(
                request.isJpgJpeg(), request.isDocDocx(),
                request.isPptPptx(), request.isTifTiff());
        try {
            user.setPreferenceJson(objectMapper.writeValueAsString(response));
        } catch (Exception ex) {
            throw new BizException(ResultCode.INTERNAL_ERROR, "偏好保存失败");
        }
        userMapper.updateById(user);
        return Result.ok(response);
    }

    private User currentUser() {
        if (RoleEnum.GUEST.name().equals(BaseContext.getUserRole())) {
            throw new BizException(ResultCode.FORBIDDEN, "游客不保存格式偏好");
        }
        User user = userMapper.selectById(BaseContext.getUserId());
        if (user == null) throw new BizException(ResultCode.UNAUTHORIZED, "账号不存在");
        return user;
    }

    private FormatPreferenceResponse parse(String json) {
        if (json == null || json.isBlank()) {
            return new FormatPreferenceResponse(false, false, false, false);
        }
        try {
            return objectMapper.readValue(json, FormatPreferenceResponse.class);
        } catch (Exception ex) {
            return new FormatPreferenceResponse(false, false, false, false);
        }
    }
}
