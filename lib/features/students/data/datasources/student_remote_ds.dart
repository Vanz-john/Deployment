// lib/features/students/data/datasources/student_remote_ds.dart
import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/student_model.dart';

class StudentRemoteDataSource {
  final Dio _dio = DioClient().dio;

  Future<Map<String, dynamic>> getStudents({int page = 1, String? search}) async {
    final response = await _dio.get(
      ApiConstants.students,
      queryParameters: {
        'page': page,
        'per_page': ApiConstants.defaultPerPage,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    final data = response.data as Map<String, dynamic>;
    final items = (data['data'] as List)
        .map((e) => StudentModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final total =
        (data['total'] ?? data['meta']?['total'] ?? items.length) as int;
    final lastPage =
        (data['last_page'] ?? data['meta']?['last_page'] ?? 1) as int;

    return {
      'students': items,
      'total': total,
      'last_page': lastPage,
    };
  }

  Future<StudentModel> getStudent(int id) async {
    final response = await _dio.get(ApiConstants.student(id));
    return StudentModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<StudentModel> createStudent(Map<String, dynamic> data) async {
    final response = await _dio.post(ApiConstants.students, data: data);
    return StudentModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  Future<StudentModel> updateStudent(int id, Map<String, dynamic> data) async {
    final response = await _dio.put(ApiConstants.student(id), data: data);
    return StudentModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  Future<void> deleteStudent(int id) async {
    await _dio.delete(ApiConstants.student(id));
  }
}

