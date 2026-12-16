import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/api_constants.dart';
import '../core/network/dio_client.dart';

class AuthService {
  static final AuthService _instance = AuthService._();
  factory AuthService() => _instance;
  AuthService._();

  final DioClient _dioClient = DioClient();

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    String? passwordConfirmation,
    String? studentId,
    String role = 'student',
  }) async {
    final response = await _dioClient.dio.post(
      ApiConstants.register,
      data: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'password_confirmation': passwordConfirmation ?? password,
        'role': role,
        if (studentId != null && studentId.trim().isNotEmpty)
          'student_id': studentId.trim(),
      },
    );

    final data = response.data as Map<String, dynamic>;
    final innerData = (data['data'] as Map<String, dynamic>?) ?? data;
    final token = innerData['token'] as String?;
    final user = innerData['user'] as Map<String, dynamic>? ?? {};

    if (token != null) {
      await _dioClient.saveToken(token);
    }
    await _saveUser(user);
    return user;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _dioClient.dio.post(
      ApiConstants.login,
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final innerData = (data['data'] as Map<String, dynamic>?) ?? data;
    final token = innerData['token'] as String?;
    final user = innerData['user'] as Map<String, dynamic>? ?? {};

    if (token != null) {
      await _dioClient.saveToken(token);
    }
    await _saveUser(user);
    return user;
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _dioClient.dio.get(ApiConstants.me);
    final data = response.data as Map<String, dynamic>;
    final user = (data['data'] as Map<String, dynamic>?) ?? data;
    await _saveUser(user);
    return user;
  }

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? studentId,
  }) async {
    final response = await _dioClient.dio.put(
      '/auth/profile',
      data: {
        'name': name.trim(),
        if (studentId != null && studentId.trim().isNotEmpty)
          'student_id': studentId.trim(),
      },
    );

    final data = response.data as Map<String, dynamic>;
    final user = (data['data'] as Map<String, dynamic>?) ?? data;
    await _saveUser(user);
    return user;
  }

  Future<void> logout() async {
    try {
      await _dioClient.dio.post(ApiConstants.logout);
    } catch (_) {
      // Ignore network errors on logout
    } finally {
      await _dioClient.clearToken();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_data');
    }
  }

  Future<Map<String, dynamic>?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('user_data');
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<bool> isAuthenticated() async {
    return await _dioClient.hasToken();
  }

  Future<void> _saveUser(Map<String, dynamic> user) async {
    if (user.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_data', jsonEncode(user));
    }
  }
}
