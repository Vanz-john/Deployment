// lib/features/students/data/datasources/student_local_ds.dart
//
// Hive box used as an offline cache. Data is refreshed on successful API calls
// and served stale when the network is unavailable.
import 'package:hive_flutter/hive_flutter.dart';
import '../models/student_model.dart';

class StudentLocalDataSource {
  static const _boxName = 'students_cache';

  Future<Box<StudentModel>> _box() async =>
      Hive.isBoxOpen(_boxName)
          ? Hive.box<StudentModel>(_boxName)
          : await Hive.openBox<StudentModel>(_boxName);

  Future<List<StudentModel>> getCachedStudents() async {
    final box = await _box();
    return box.values.toList();
  }

  Future<void> cacheStudents(List<StudentModel> students) async {
    final box = await _box();
    await box.clear();
    final map = {for (final s in students) s.id: s};
    await box.putAll(map);
  }

  Future<void> putStudent(StudentModel student) async {
    final box = await _box();
    await box.put(student.id, student);
  }

  Future<void> removeStudent(int id) async {
    final box = await _box();
    await box.delete(id);
  }
}

