import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/errors/app_exception.dart';
import '../features/students/presentation/screens/student_list_screen.dart';
import '../services/auth_service.dart';
import 'admin_announcements_screen.dart';
import 'admin_events_screen.dart';
import 'admin_notifications_screen.dart';
import 'profile_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  bool _isCheckingRole = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkRole();
  }

  Future<void> _checkRole() async {
    try {
      final user = await AuthService().getMe();
      if (!mounted) return;
      if (user['role'] != 'admin') {
        context.go('/home');
        return;
      }
      setState(() => _isCheckingRole = false);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isCheckingRole = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingRole) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('Return to sign in'),
              ),
            ],
          ),
        ),
      );
    }

    final screens = [
      const StudentListScreen(),
      const AdminAnnouncementsScreen(),
      const AdminEventsScreen(),
      const AdminNotificationsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Students',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'Announcements',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Events',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Notifications',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
