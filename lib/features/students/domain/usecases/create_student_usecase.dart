// lib/features/students/domain/usecases/create_student_usecase.dart
import '../repositories/student_repository.dart';
import '../entities/student.dart';

class CreateStudentUseCase {
  final StudentRepository _repo;
  CreateStudentUseCase(this._repo);

  Future<Student> call(Map<String, dynamic> data) => _repo.createStudent(data);
}

