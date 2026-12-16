// lib/app/router.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/students/presentation/screens/student_list_screen.dart';
import '../features/students/presentation/screens/student_form_screen.dart';
import '../features/students/presentation/screens/student_detail_screen.dart';
import '../features/students/presentation/providers/student_provider.dart';
import '../screens/login_screen.dart';
import '../screens/register_screen.dart';
import '../screens/home_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/chatbot_history_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, __) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, __) => const HomeScreen(),
      ),
      GoRoute(
        path: '/chatbot/history',
        builder: (_, __) => const ChatbotHistoryScreen(),
      ),
      GoRoute(
        path: '/students',
        builder: (_, __) => const StudentListScreen(),
        routes: [
          GoRoute(
            path: 'create',
            builder: (_, __) => const StudentFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (ctx, state) {
              final id = int.parse(state.pathParameters['id']!);
              return StudentDetailScreen(studentId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (ctx, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  final student = ProviderScope.containerOf(ctx)
                      .read(studentListProvider)
                      .students
                      .firstWhere((s) => s.id == id);
                  return StudentFormScreen(student: student);
                },
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
