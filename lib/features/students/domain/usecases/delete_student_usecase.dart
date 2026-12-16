// lib/features/students/domain/usecases/delete_student_usecase.dart
import '../repositories/student_repository.dart';

class DeleteStudentUseCase {
  final StudentRepository _repo;
  DeleteStudentUseCase(this._repo);

  Future<void> call(int id) => _repo.deleteStudent(id);
}

