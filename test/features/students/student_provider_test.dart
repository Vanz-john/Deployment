// test/features/students/student_provider_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_connect/features/students/domain/entities/student.dart';
import 'package:campus_connect/features/students/domain/repositories/student_repository.dart';
import 'package:campus_connect/features/students/presentation/providers/student_provider.dart';

class FakeStudentRepository implements StudentRepository {
  List<Student> storage = [];

  FakeStudentRepository([List<Student>? initial]) {
    if (initial != null) storage = List.from(initial);
  }

  @override
  Future<({List<Student> students, int total, int lastPage})> getStudents({
    int page = 1,
    String? search,
  }) async {
    var list = storage;
    if (search != null && search.isNotEmpty) {
      list = list.where((s) => s.name.contains(search)).toList();
    }
    return (students: list, total: list.length, lastPage: 1);
  }

  @override
  Future<Student> getStudent(int id) async {
    return storage.firstWhere((s) => s.id == id);
  }

  @override
  Future<Student> createStudent(Map<String, dynamic> data) async {
    final s = Student(
      id: storage.length + 1,
      name: data['name'] as String,
      email: data['email'] as String,
      course: data['course'] as String,
      yearLevel: data['year_level'] as int,
      studentNumber: data['student_number'] as String?,
      createdAt: DateTime.now(),
    );
    storage.add(s);
    return s;
  }

  @override
  Future<Student> updateStudent(int id, Map<String, dynamic> data) async {
    final index = storage.indexWhere((s) => s.id == id);
    final updated = storage[index].copyWith(
      name: data['name'] as String?,
      email: data['email'] as String?,
      course: data['course'] as String?,
      yearLevel: data['year_level'] as int?,
      studentNumber: data['student_number'] as String?,
    );
    storage[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteStudent(int id) async {
    storage.removeWhere((s) => s.id == id);
  }
}

void main() {
  final fakeStudent = Student(
    id: 1,
    name: 'Juan dela Cruz',
    email: 'juan@nemsu.edu.ph',
    course: 'BSCS',
    yearLevel: 2,
    createdAt: DateTime(2025, 1, 10),
  );

  test('studentListNotifier fetches students on load', () async {
    final fakeRepo = FakeStudentRepository([fakeStudent]);
    final container = ProviderContainer(
      overrides: [
        studentRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    // Read provider
    final state = container.read(studentListProvider);
    expect(state.isLoading, isTrue);

    // Wait for microtask / async fetch
    await container.read(studentListProvider.notifier).fetchStudents();

    final updatedState = container.read(studentListProvider);
    expect(updatedState.isLoading, isFalse);
    expect(updatedState.students.length, 1);
    expect(updatedState.students.first.name, 'Juan dela Cruz');
  });

  test('studentListNotifier creates and prepends student', () async {
    final fakeRepo = FakeStudentRepository([]);
    final container = ProviderContainer(
      overrides: [
        studentRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    await container.read(studentListProvider.notifier).createStudent({
      'name': 'Maria Clara',
      'email': 'maria@nemsu.edu.ph',
      'course': 'BSIT',
      'year_level': 1,
    });

    final state = container.read(studentListProvider);
    expect(state.students.length, 1);
    expect(state.students.first.name, 'Maria Clara');
  });

  test('studentListNotifier optimistic delete removes student immediately', () async {
    final fakeRepo = FakeStudentRepository([fakeStudent]);
    final container = ProviderContainer(
      overrides: [
        studentRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    await container.read(studentListProvider.notifier).fetchStudents();
    expect(container.read(studentListProvider).students.length, 1);

    await container.read(studentListProvider.notifier).deleteStudent(1);
    expect(container.read(studentListProvider).students.isEmpty, isTrue);
  });
}

