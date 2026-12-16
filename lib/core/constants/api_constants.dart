
import 'package:flutter/foundation.dart';

class ApiConstants {
  ApiConstants._();

  static String get baseUrl {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredUrl.isNotEmpty) {
      final normalized = configuredUrl.replaceFirst(RegExp(r'/+$'), '');
      return normalized.endsWith('/api/v1')
          ? normalized
          : '$normalized/api/v1';
    }

    if (kIsWeb) {
      return 'http://127.0.0.1:3000/api/v1';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:3000/api/v1';

      default:
        return 'http://127.0.0.1:3000/api/v1';
    }
  }

  // Student endpoints
  static const String students = '/students';
  static String student(int id) => '/students/$id';

  // Authentication endpoints
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String logout = '/auth/logout';
  static const String me = '/auth/me';
  static const String announcements = '/announcements';
  static const String events = '/events';
  static const String schedule = '/schedule';
  static const String notifications = '/notifications';

  // Pagination
  static const int defaultPerPage = 10;
}
