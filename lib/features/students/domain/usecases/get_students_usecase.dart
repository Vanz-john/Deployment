// lib/features/students/domain/usecases/get_students_usecase.dart
import '../repositories/student_repository.dart';
import '../entities/student.dart';

class GetStudentsUseCase {
  final StudentRepository _repo;
  GetStudentsUseCase(this._repo);

  Future<({List<Student> students, int total, int lastPage})> call({
    int page = 1,
    String? search,
  }) =>
      _repo.getStudents(page: page, search: search);
}

