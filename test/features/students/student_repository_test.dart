// test/features/students/student_repository_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:campus_connect/features/students/data/datasources/student_remote_ds.dart';
import 'package:campus_connect/features/students/data/datasources/student_local_ds.dart';
import 'package:campus_connect/features/students/data/models/student_model.dart';
import 'package:campus_connect/features/students/data/repositories/student_repository_impl.dart';
import 'package:campus_connect/core/errors/app_exception.dart';

@GenerateMocks([StudentRemoteDataSource, StudentLocalDataSource])
import 'student_repository_test.mocks.dart';

void main() {
  late MockStudentRemoteDataSource mockRemote;
  late MockStudentLocalDataSource mockLocal;
  late StudentRepositoryImpl repo;

  setUp(() {
    mockRemote = MockStudentRemoteDataSource();
    mockLocal = MockStudentLocalDataSource();
    repo = StudentRepositoryImpl(remote: mockRemote, local: mockLocal);
  });

  final fakeModel = StudentModel(
    id: 1,
    name: 'Juan dela Cruz',
    email: 'juan@nemsu.edu.ph',
    course: 'BSCS',
    yearLevel: 2,
    createdAt: DateTime(2025, 1, 10),
  );

  group('getStudents', () {
    test('returns students from remote and caches them', () async {
      when(mockRemote.getStudents(page: 1)).thenAnswer(
          (_) async => {'students': [fakeModel], 'total': 1, 'last_page': 1});
      when(mockLocal.cacheStudents([fakeModel])).thenAnswer((_) async {});

      final result = await repo.getStudents();

      expect(result.students.length, 1);
      expect(result.students.first.name, 'Juan dela Cruz');
      verify(mockLocal.cacheStudents([fakeModel])).called(1);
    });

    test('returns cached students when network fails', () async {
      when(mockRemote.getStudents(page: 1))
          .thenThrow(const NetworkException('No internet'));
      when(mockLocal.getCachedStudents()).thenAnswer((_) async => [fakeModel]);

      final result = await repo.getStudents();

      expect(result.students.length, 1);
      expect(result.students.first.name, 'Juan dela Cruz');
    });

    test('rethrows NetworkException when cache is also empty', () async {
      when(mockRemote.getStudents(page: 1))
          .thenThrow(const NetworkException('No internet'));
      when(mockLocal.getCachedStudents()).thenAnswer((_) async => []);

      expect(() => repo.getStudents(), throwsA(isA<NetworkException>()));
    });
  });

  group('deleteStudent', () {
    test('calls remote delete and removes from local cache', () async {
      when(mockRemote.deleteStudent(1)).thenAnswer((_) async {});
      when(mockLocal.removeStudent(1)).thenAnswer((_) async {});

      await repo.deleteStudent(1);

      verify(mockRemote.deleteStudent(1)).called(1);
      verify(mockLocal.removeStudent(1)).called(1);
    });
  });
}

