// lib/core/network/dio_client.dart
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/api_constants.dart';
import '../errors/app_exception.dart';

class DioClient {
  DioClient._();
  static final DioClient _instance = DioClient._();
  factory DioClient() => _instance;

  static const _storage = FlutterSecureStorage();
  late final Dio _dio = _buildDio();
  Dio get dio => _dio;

  // Save token after successful login
Future<void> saveToken(String token) async {
  await _storage.write(
    key: 'auth_token',
    value: token,
  );
}

// Check whether a token is saved
Future<bool> hasToken() async {
  final token = await _storage.read(key: 'auth_token');
  return token != null && token.isNotEmpty;
}

// Remove token after logout
Future<void> clearToken() async {
  await _storage.delete(key: 'auth_token');
}

  Dio _buildDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    // ── Auth interceptor: inject Bearer token on every request ──
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'auth_token');

          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) {
          throw _mapError(e);
        },
      ),
    );

    return dio;
  }

  /// Maps DioException → typed AppException
  static AppException _mapError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return const NetworkException('Connection timed out. Check your network.');
      case DioExceptionType.connectionError:
        return const NetworkException('No internet connection.');
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode ?? 0;
        final data = e.response?.data;
        final msg = data is Map
            ? data['message'] as String? ?? 'Server error'
            : 'Server error';
        final rawErrors = data is Map ? data['errors'] as Map? : null;
        final errors = rawErrors?.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        if (status >= 500) return ServerException(msg);
        return ClientException(msg, status, errors: errors);
      default:
        return UnknownException(e.message ?? 'An unexpected error occurred.');
    }
  }
}

