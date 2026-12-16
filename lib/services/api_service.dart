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

  Future<Announcement> createAnnouncement(Map<String, dynamic> data) async {
    final response = await _dio.post(ApiConstants.announcements, data: data);
    return Announcement.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
    );
  }

  Future<Announcement> updateAnnouncement(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.put(
      '${ApiConstants.announcements}/$id',
      data: data,
    );
    return Announcement.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
    );
  }

  Future<void> deleteAnnouncement(int id) async {
    await _dio.delete('${ApiConstants.announcements}/$id');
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

  Future<Event> createEvent(Map<String, dynamic> data) async {
    final response = await _dio.post(ApiConstants.events, data: data);
    return Event.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
    );
  }

  Future<Event> updateEvent(int id, Map<String, dynamic> data) async {
    final response = await _dio.put('${ApiConstants.events}/$id', data: data);
    return Event.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
    );
  }

  Future<void> deleteEvent(int id) async {
    await _dio.delete('${ApiConstants.events}/$id');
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

  Future<List<Map<String, dynamic>>> getNotificationBroadcasts() async {
    final response = await _dio.get('/admin/notifications');
    return (response.data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> createNotificationBroadcast(
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.post('/admin/notifications', data: data);
    return Map<String, dynamic>.from(response.data['data'] as Map);
  }

  Future<void> updateNotificationBroadcast(
    String id,
    Map<String, dynamic> data,
  ) async {
    await _dio.put('/admin/notifications/$id', data: data);
  }

  Future<void> deleteNotificationBroadcast(String id) async {
    await _dio.delete('/admin/notifications/$id');
  }

  Future<List<Map<String, dynamic>>> getChatbotMessages() async {
    final response = await _dio.get('/chatbot/messages');
    return (response.data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> deleteChatbotMessage(int id) async {
    await _dio.delete('/chatbot/messages/$id');
  }
}
