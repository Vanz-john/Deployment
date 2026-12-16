// lib/app/app.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'router.dart';

class CampusConnectApp extends ConsumerWidget {
  const CampusConnectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'CampusConnect',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0070C0),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}

