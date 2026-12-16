import 'package:dio/dio.dart';
import '../core/constants/api_constants.dart';
import '../core/network/dio_client.dart';
import '../models/announcement.dart';
import '../models/event.dart';
import '../models/schedule.dart';

class ApiService {
  static final ApiService _instance = ApiService._();
  factory ApiService() => _instance;
  ApiService._();

  final Dio _dio = DioClient().dio;

  Future<List<Announcement>> getAnnouncements({String? category, bool? pinned}) async {
    final response = await _dio.get(
      ApiConstants.announcements,
      queryParameters: {
        if (category != null) 'category': category,
        if (pinned != null) 'pinned': pinned,
      },
    );
    return (response.data as List)
        .map((item) => Announcement.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<Event>> getEvents({String? category, String? status}) async {
    final response = await _dio.get(
      ApiConstants.events,
      queryParameters: {
        if (category != null) 'category': category,
        if (status != null) 'status': status,
      },
    );
    return (response.data as List)
        .map((item) => Event.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> rsvpToEvent(int eventId) async {
    final response = await _dio.post('${ApiConstants.events}/$eventId/rsvp');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<ScheduleData> getSchedule() async {
    final response = await _dio.get(ApiConstants.schedule);
    return ScheduleData.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> getNotifications({bool unreadOnly = false, String? type}) async {
    final response = await _dio.get(
      ApiConstants.notifications,
      queryParameters: {
        if (unreadOnly) 'unread_only': true,
        if (type != null) 'type': type,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> markNotificationRead(int notificationId) async {
    await _dio.put('${ApiConstants.notifications}/$notificationId/read');
  }

  Future<void> deleteNotification(int notificationId) async {
    await _dio.delete('${ApiConstants.notifications}/$notificationId');
  }
}
