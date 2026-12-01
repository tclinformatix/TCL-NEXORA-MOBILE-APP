import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/attendance/my_regularization_request_models.dart';
import 'package:nexora/providers/attendanceProviders/my_regularization_request_provider.dart';
import 'package:nexora/repositories/attendanceRepositories/my_regularization_request_repository.dart';
import 'package:nexora/screens/attendance/my_regularization_request_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';

class _Repository extends Fake implements MyRegularizationRequestRepository {
  @override
  Future<MyRegularizationAttendanceModel> fetchAttendance({
    required int companyId,
    required DateTime date,
  }) async => MyRegularizationAttendanceModel(
    id: 5,
    employeeId: 'E-1',
    employeeName: 'Ayesha Rahman',
    date: '2026-11-10',
    checkInTime: DateTime(2026, 11, 10, 9, 15),
    checkOutTime: DateTime(2026, 11, 10, 18, 5),
    status: 'late',
    isRegularized: false,
    isLocked: false,
    appliedForRegularization: false,
  );
}

class _Provider extends MyRegularizationRequestProvider {
  _Provider() : super(repository: _Repository());

  @override
  int? get selectedCompanyId => 1;

  @override
  Map<String, String> get attendanceChoices => const {
    'present': 'Present',
    'late': 'Late',
  };
}

void main() {
  testWidgets('picking a date fills the times but not the requested status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<MyRegularizationRequestProvider>(
        create: (_) => _Provider(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: MyRegularizationCreateModal()),
        ),
      ),
    );
    // The date field is the only text field until a day is picked.
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Select Requested Status'), findsOneWidget);
    expect(find.text('09:15 AM'), findsOneWidget);
    expect(find.text('06:05 PM'), findsOneWidget);

    await tester.tap(find.text('Submit Request'));
    await tester.pump();
    expect(find.text('Select a requested status.'), findsOneWidget);
  });

  testWidgets('opened on a day, it reads that day without being asked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<MyRegularizationRequestProvider>(
        create: (_) => _Provider(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: MyRegularizationCreateModal(
              initialDate: DateTime(2026, 11, 10),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('10/11/2026'), findsOneWidget);
    expect(find.text('09:15 AM'), findsOneWidget);
    expect(find.text('06:05 PM'), findsOneWidget);
  });
}
