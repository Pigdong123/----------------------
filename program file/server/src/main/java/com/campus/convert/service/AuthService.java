package com.campus.convert.service;

import com.campus.convert.domain.dto.LoginRequest;
import com.campus.convert.domain.dto.LoginResponse;
import com.campus.convert.domain.dto.RegisterRequest;
import com.campus.convert.security.LoginUser;

/**
 * 认证服务：注册 / 登录 / 退出 / 当前用户
 */
public interface AuthService {

    default LoginUser register(RegisterRequest request) {
        return register(request, null);
    }

    LoginUser register(RegisterRequest request, String guestToken);

    default LoginResponse login(LoginRequest request) {
        return login(request, null);
    }

    LoginResponse login(LoginRequest request, String guestToken);

    LoginUser guest();

    void guestLogout(String token);

    void logout();

    LoginUser currentUser();
}
