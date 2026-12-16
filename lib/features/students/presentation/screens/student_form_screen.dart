// lib/features/students/presentation/screens/student_form_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/student_provider.dart';
import '../../domain/entities/student.dart';
import '../../../../core/errors/app_exception.dart';

class StudentFormScreen extends ConsumerStatefulWidget {
  /// Pass an existing [student] for edit mode; null for create mode.
  final Student? student;
  const StudentFormScreen({super.key, this.student});

  @override
  ConsumerState<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends ConsumerState<StudentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameCtrl = TextEditingController(text: widget.student?.name);
  late final _emailCtrl = TextEditingController(text: widget.student?.email);
  late final _courseCtrl = TextEditingController(text: widget.student?.course);
  late final _snumCtrl =
      TextEditingController(text: widget.student?.studentNumber);
  late int _yearLevel = widget.student?.yearLevel ?? 1;
  bool _isSaving = false;

  bool get _isEdit => widget.student != null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final data = {
      'name': _nameCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'course': _courseCtrl.text.trim(),
      'year_level': _yearLevel,
      'student_number':
          _snumCtrl.text.trim().isEmpty ? null : _snumCtrl.text.trim(),
    };

    try {
      if (_isEdit) {
        await ref
            .read(studentListProvider.notifier)
            .updateStudent(widget.student!.id, data);
      } else {
        await ref
            .read(studentListProvider.notifier)
            .createStudent(data);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Student ${_isEdit ? "updated" : "created"} successfully!')),
        );
        context.pop();
      }
    } on ClientException catch (e) {
      _showError(e.message, validationErrors: e.errors);
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg, {Map<String, dynamic>? validationErrors}) {
    final detail = validationErrors?.entries
        .map((e) => '${e.key}: ${(e.value as List).join(", ")}')
        .join('\n');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(detail ?? msg),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Student' : 'New Student'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Name
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Name is required.'
                    : null,
              ),
              const SizedBox(height: 16),
              // Email
              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Email Address *',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Email is required.';
                  }
                  if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.]+$')
                      .hasMatch(v.trim())) {
                    return 'Enter a valid email.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Course
              TextFormField(
                controller: _courseCtrl,
                decoration: const InputDecoration(
                  labelText: 'Course *',
                  prefixIcon: Icon(Icons.school_outlined),
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.characters,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Course is required.'
                    : null,
              ),
              const SizedBox(height: 16),
              // Year Level
              DropdownButtonFormField<int>(
                initialValue: _yearLevel,
                decoration: const InputDecoration(
                  labelText: 'Year Level *',
                  prefixIcon: Icon(Icons.format_list_numbered),
                  border: OutlineInputBorder(),
                ),
                items: List.generate(
                  5,
                  (i) => DropdownMenuItem(
                      value: i + 1, child: Text('Year ${i + 1}')),
                ),
                onChanged: (v) => setState(() => _yearLevel = v!),
              ),
              const SizedBox(height: 16),
              // Student Number (optional)
              TextFormField(
                controller: _snumCtrl,
                decoration: const InputDecoration(
                  labelText: 'Student Number (optional)',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32),
              // Submit
              FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(_isEdit ? Icons.save_outlined : Icons.add),
                label: Text(_isEdit ? 'Save Changes' : 'Create Student'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _courseCtrl.dispose();
    _snumCtrl.dispose();
    super.dispose();
  }
}

