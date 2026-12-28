import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../utils/json_utils.dart';
import 'api_exception.dart';
import 'runtime_config.dart';

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  late final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(minutes: 5),
      receiveTimeout: const Duration(minutes: 5),
    ),
  );

  String _baseUrl = defaultBaseUrl();
  String? _token;
  void Function()? onUnauthorized;

  String get baseUrl => _baseUrl;

  static String defaultBaseUrl() {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;
    final runtime = runtimeApiBaseUrl();
    if (runtime != null && runtime.isNotEmpty) return runtime;
    if (kIsWeb) {
      final origin = Uri.base;
      // 本地开发（flutter run / vite 起的页面）没有反向代理，直连后端 8080；
      // 正式部署同源由 nginx 反代 /api/，避免 CORS
      if (origin.host == 'localhost' || origin.host == '127.0.0.1') {
        return 'http://${origin.host}:8080/api';
      }
      return '/api';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080/api';
    }
    return 'http://localhost:8080/api';
  }

  static String normalize(String url) {
    var result = url.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  void configure({String? baseUrl, String? token}) {
    if (baseUrl != null && baseUrl.trim().isNotEmpty) {
      _baseUrl = normalize(baseUrl);
    }
    _token = token;
    _dio.options.baseUrl = _baseUrl;
  }

  Map<String, String>? get _authHeaders =>
      _token == null ? null : {'Authorization': 'Bearer $_token'};

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(headers: _authHeaders),
      );
      return _unwrap(response);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<dynamic> post(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    try {
      final merged = <String, String>{
        ...?_authHeaders,
        ...?headers,
      };
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: query,
        options: Options(headers: merged.isEmpty ? null : merged),
      );
      return _unwrap(response);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<dynamic> put(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        path,
        data: data,
        queryParameters: query,
        options: Options(headers: _authHeaders),
      );
      return _unwrap(response);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.delete<dynamic>(
        path,
        queryParameters: query,
        options: Options(headers: _authHeaders),
      );
      return _unwrap(response);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<dynamic> upload(
    String path,
    FormData data, {
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(headers: _authHeaders),
        onSendProgress: onProgress,
      );
      return _unwrap(response);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<Uint8List> download(
    String path, {
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        options: Options(
          responseType: ResponseType.bytes,
          headers: _authHeaders,
        ),
        onReceiveProgress: onProgress,
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  dynamic _unwrap(Response<dynamic> response) {
    final body = response.data;
    if (body is Map) {
      final code = body['code'];
      if (code is num) {
        final intCode = code.toInt();
        if (intCode == 200) return body['data'];
        if (intCode == 401) onUnauthorized?.call();
        throw ApiException(
          intCode,
          asString(body['message'], '请求失败'),
          data: body['data'],
        );
      }
    }
    return body;
  }

  ApiException _mapError(DioException error) {
    final status = error.response?.statusCode;
    final mapped = mapErrorPayload(error.response?.data, status: status);
    if (mapped != null) {
      if (mapped.code == 401 || status == 401) {
        onUnauthorized?.call();
      }
      return mapped;
    }
    if (status == 401) {
      onUnauthorized?.call();
      return const ApiException(401, '登录已过期，请重新登录');
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(-2, '请求超时，请检查网络后重试');
      case DioExceptionType.connectionError:
        return const ApiException(-1, '无法连接服务器，请检查网络或服务器地址');
      case DioExceptionType.badResponse:
        return ApiException(status ?? -3, '服务器返回异常（${status ?? '-'}）');
      default:
        return const ApiException(-4, '网络异常，请稍后重试');
    }
  }

  /// 解析错误响应体：JSON Map 或下载接口以 bytes 形式返回的 JSON（404/409/413 等）。
  /// 解析失败返回 null，由调用方降级为通用错误。
  static ApiException? mapErrorPayload(dynamic data, {int? status}) {
    dynamic payload = data;
    if (data is List<int>) {
      try {
        payload = jsonDecode(utf8.decode(data, allowMalformed: true));
      } catch (_) {
        return null;
      }
    }
    if (payload is Map && payload['message'] != null) {
      final code = asInt(payload['code'], status ?? 0);
      return ApiException(
        code,
        asString(payload['message'], '请求失败'),
        data: payload['data'],
      );
    }
    return null;
  }
}
