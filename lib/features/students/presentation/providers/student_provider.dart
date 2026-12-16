// lib/features/students/presentation/providers/student_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/student_repository_impl.dart';
import '../../domain/entities/student.dart';
import '../../domain/repositories/student_repository.dart';
import '../../domain/usecases/get_students_usecase.dart';
import '../../domain/usecases/create_student_usecase.dart';
import '../../domain/usecases/update_student_usecase.dart';
import '../../domain/usecases/delete_student_usecase.dart';

// ── Repository provider ──────────────────────────────────────
final studentRepositoryProvider = Provider<StudentRepository>((ref) {
  return StudentRepositoryImpl();
});

// ── Use-case providers ───────────────────────────────────────
final getStudentsUseCaseProvider = Provider((ref) =>
    GetStudentsUseCase(ref.watch(studentRepositoryProvider)));

final createStudentUseCaseProvider = Provider((ref) =>
    CreateStudentUseCase(ref.watch(studentRepositoryProvider)));

final updateStudentUseCaseProvider = Provider((ref) =>
    UpdateStudentUseCase(ref.watch(studentRepositoryProvider)));

final deleteStudentUseCaseProvider = Provider((ref) =>
    DeleteStudentUseCase(ref.watch(studentRepositoryProvider)));

// ── Search query provider ────────────────────────────────────
final studentSearchProvider = StateProvider<String>((ref) => '');

// ── Student list state ───────────────────────────────────────
class StudentListState {
  final List<Student> students;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final int currentPage;
  final int lastPage;
  final int total;

  const StudentListState({
    this.students = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
  });

  bool get hasMore => currentPage < lastPage;

  StudentListState copyWith({
    List<Student>? students,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    int? currentPage,
    int? lastPage,
    int? total,
  }) =>
      StudentListState(
        students: students ?? this.students,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        error: error,
        currentPage: currentPage ?? this.currentPage,
        lastPage: lastPage ?? this.lastPage,
        total: total ?? this.total,
      );
}

class StudentListNotifier extends AutoDisposeNotifier<StudentListState> {
  @override
  StudentListState build() {
    // Auto-fetch when the notifier is first read
    Future.microtask(() => fetchStudents());
    return const StudentListState(isLoading: true);
  }

  GetStudentsUseCase get _getStudents =>
      ref.read(getStudentsUseCaseProvider);
  CreateStudentUseCase get _createStudent =>
      ref.read(createStudentUseCaseProvider);
  UpdateStudentUseCase get _updateStudent =>
      ref.read(updateStudentUseCaseProvider);
  DeleteStudentUseCase get _deleteStudent =>
      ref.read(deleteStudentUseCaseProvider);

  /// Fetch page 1 (or refresh)
  Future<void> fetchStudents({String? search}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await _getStudents(page: 1, search: search);
      state = state.copyWith(
        students: result.students,
        isLoading: false,
        currentPage: 1,
        lastPage: result.lastPage,
        total: result.total,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Append next page (infinite scroll)
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore) return;
    final search = ref.read(studentSearchProvider);
    state = state.copyWith(isLoadingMore: true);
    try {
      final result =
          await _getStudents(page: state.currentPage + 1, search: search);
      state = state.copyWith(
        students: [...state.students, ...result.students],
        isLoadingMore: false,
        currentPage: state.currentPage + 1,
        lastPage: result.lastPage,
        total: result.total,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  Future<void> createStudent(Map<String, dynamic> data) async {
    final student = await _createStudent(data);
    // Optimistic prepend
    state = state.copyWith(
      students: [student, ...state.students],
      total: state.total + 1,
    );
  }

  Future<void> updateStudent(int id, Map<String, dynamic> data) async {
    final updated = await _updateStudent(id, data);
    state = state.copyWith(
      students: state.students
          .map((s) => s.id == id ? updated : s)
          .toList(),
    );
  }

  /// Optimistic delete — removes from list immediately, restores on failure
  Future<void> deleteStudent(int id) async {
    final prev = state.students;
    state = state.copyWith(
      students: state.students.where((s) => s.id != id).toList(),
      total: state.total - 1,
    );
    try {
      await _deleteStudent(id);
    } catch (e) {
      // Restore on failure
      state = state.copyWith(
          students: prev, total: prev.length, error: e.toString());
      rethrow;
    }
  }
}

final studentListProvider =
    AutoDisposeNotifierProvider<StudentListNotifier, StudentListState>(
  StudentListNotifier.new,
);

