import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_connect/app/app.dart';
import 'package:campus_connect/features/students/presentation/providers/student_provider.dart';
import 'features/students/student_provider_test.dart';

void main() {
  testWidgets('CampusConnectApp renders', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentRepositoryProvider.overrideWithValue(FakeStudentRepository()),
        ],
        child: const CampusConnectApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CampusConnectApp), findsOneWidget);
  });
}
