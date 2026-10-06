import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_encashment_management_models.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/leaveManagement/my_encashment_request_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_encashment_management_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_encashment_management_repository.dart';
import 'package:nexora/screens/leaveManagement/modals/employee_encashment_form_modal.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

MyEncashableModel _encashable({bool canEncash = true}) {
  return MyEncashableModel(
    year: 2026,
    leaveType: 'Earned Leave',
    eligibilityMonthsRequired: 12,
    monthsOfService: 24,
    earnedLeaveBalance: 13,
    pendingLeaveDays: 0,
    usableBalance: 13,
    encashmentPercentage: 10,
    maxEncashableDays: 1,
    requestsAllowedPerYear: 2,
    requestsUsedThisYear: 0,
    requestsRemaining: 2,
    salaryPerDay: 4000,
    estimatedMaxAmount: 4000,
    canEncash: canEncash,
    reasons: canEncash ? const [] : const ['Not enough earned leave balance.'],
  );
}

class _FakeRepository implements EmployeeEncashmentManagementRepository {
  final List<String> encashableEmployees = [];
  bool canEncash = true;

  @override
  Future<EmployeeEncashmentUtilsResponse> fetchStaticUtils() async {
    return const EmployeeEncashmentUtilsResponse(
      companies: [
        EmployeeLeaveCompanyModel(id: 1, name: 'Tanvir', shortName: 'TCL'),
      ],
      statuses: {'Draft': 'Draft'},
    );
  }

  @override
  Future<UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return const UtilsPaginatedList(
      count: 1,
      next: null,
      results: [
        EmployeeLeaveEmployeeOptionModel(
          employeeId: 'TCL10002',
          firstName: 'Masudur',
          middleName: '',
          lastName: 'Rahman',
          departmentName: 'Top Management',
          designationTitle: 'Director',
        ),
      ],
    );
  }

  @override
  Future<MyEncashableModel> fetchEncashable({
    required String employeeId,
    int? companyId,
    int? year,
    int? encashmentId,
  }) async {
    encashableEmployees.add(employeeId);
    return _encashable(canEncash: canEncash);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _host(
  EmployeeEncashmentManagementProvider provider,
  Widget modal, {
  required void Function(Object?) onPopped,
}) {
  return ChangeNotifierProvider.value(
    value: provider,
    child: ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async => onPopped(
                  await showModalBottomSheet<Object>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => modal,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester) async {
  // Tall enough that the whole form is on screen.
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

bool _isEnabled(WidgetTester tester, Finder field) =>
    tester.widget<TextField>(field).enabled ?? true;

void main() {
  late _FakeRepository repository;
  late EmployeeEncashmentManagementProvider provider;
  final daysField = find.byType(TextFormField).first;

  setUp(() async {
    repository = _FakeRepository();
    provider = EmployeeEncashmentManagementProvider(repository: repository);
    await provider.fetchUtils();
  });

  testWidgets(
    'create asks for the employee first and keeps the days field disabled',
    (tester) async {
      await tester.pumpWidget(
        _host(
          provider,
          const EmployeeEncashmentFormModal.create(defaultCompanyId: 1),
          onPopped: (_) {},
        ),
      );
      await _open(tester);

      expect(find.text('Create Employee Encashment Request'), findsOneWidget);
      expect(find.text('Tanvir'), findsWidgets);
      expect(find.text('Select Employee'), findsOneWidget);
      expect(
        find.text('Number of Days Requested *', findRichText: true),
        findsOneWidget,
      );
      expect(
        _isEnabled(
          tester,
          find.descendant(of: daysField, matching: find.byType(TextField)),
        ),
        isFalse,
      );
      expect(find.textContaining('Max Allowed'), findsNothing);
      final button = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Create Request'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(button.onPressed, isNull);
      expect(repository.encashableEmployees, isEmpty);
    },
  );

  testWidgets(
    'picking an employee loads their summary, enables the days and returns the request',
    (tester) async {
      Object? popped;
      await tester.pumpWidget(
        _host(
          provider,
          const EmployeeEncashmentFormModal.create(defaultCompanyId: 1),
          onPopped: (value) => popped = value,
        ),
      );
      await _open(tester);

      await tester.tap(find.text('Select Employee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Masudur Rahman (TCL10002)').last);
      await tester.pumpAndSettle();

      expect(repository.encashableEmployees, ['TCL10002']);
      expect(find.text('Eligible'), findsOneWidget);
      expect(find.text('Max Allowed: 1 day'), findsOneWidget);
      expect(
        _isEnabled(
          tester,
          find.descendant(of: daysField, matching: find.byType(TextField)),
        ),
        isTrue,
      );

      await tester.enterText(daysField, '1');
      await tester.enterText(find.byType(TextFormField).last, ' Medical ');
      await tester.pump();
      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      final result = popped as EmployeeEncashmentFormResult;
      expect(result.employeeId, 'TCL10002');
      expect(result.numberOfDays, 1);
      expect(result.employeeComments, 'Medical');
    },
  );

  testWidgets('an over-limit entry is flagged and not submitted', (
    tester,
  ) async {
    Object? popped = 'unset';
    await tester.pumpWidget(
      _host(
        provider,
        const EmployeeEncashmentFormModal.create(defaultCompanyId: 1),
        onPopped: (value) => popped = value,
      ),
    );
    await _open(tester);
    await tester.tap(find.text('Select Employee'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masudur Rahman (TCL10002)').last);
    await tester.pumpAndSettle();

    await tester.enterText(daysField, '2');
    await tester.pump();

    expect(
      find.text('Limit exceeded! You can only request up to 1 day.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Create Request'));
    await tester.pump();
    expect(find.text('Create Employee Encashment Request'), findsOneWidget);
    expect(popped, 'unset');
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('an ineligible employee shows the reasons and cannot submit', (
    tester,
  ) async {
    repository.canEncash = false;
    await tester.pumpWidget(
      _host(
        provider,
        const EmployeeEncashmentFormModal.create(defaultCompanyId: 1),
        onPopped: (_) {},
      ),
    );
    await _open(tester);
    await tester.tap(find.text('Select Employee'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masudur Rahman (TCL10002)').last);
    await tester.pumpAndSettle();

    expect(find.text('Policy Ineligible'), findsOneWidget);
    expect(find.text('Not enough earned leave balance.'), findsOneWidget);
    expect(
      _isEnabled(
        tester,
        find.descendant(of: daysField, matching: find.byType(TextField)),
      ),
      isFalse,
    );
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Create Request'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(button.onPressed, isNull);
  });

  group('update', () {
    final details = MyEncashmentDetailModel.fromJson(const {
      'id': 5,
      'employee_details': {
        'employee_id': 'TCL10002',
        'employee_full_name': 'Md. Masudur Rahman',
      },
      'number_of_days_requested': 1,
      'employee_comments': 'Test reason',
      'status': 'Draft',
      'can_edit': true,
    });

    testWidgets('shows the employee read-only and prefills the request', (
      tester,
    ) async {
      Object? popped;
      await tester.pumpWidget(
        _host(
          provider,
          EmployeeEncashmentFormModal.edit(
            initialDetails: details,
            loadEncashableForEdit: () async => _encashable(),
          ),
          onPopped: (value) => popped = value,
        ),
      );
      await _open(tester);

      expect(find.text('Update Employee Encashment Request'), findsOneWidget);
      expect(find.text('Md. Masudur Rahman (TCL10002)'), findsOneWidget);
      expect(find.text('Select Employee'), findsNothing);
      expect(find.text('Save Changes'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Test reason'), findsOneWidget);

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final result = popped as EmployeeEncashmentFormResult;
      expect(result.employeeId, 'TCL10002');
      expect(result.numberOfDays, 1);
      expect(result.employeeComments, 'Test reason');
    });

    testWidgets('a failed summary load shows the error and retries', (
      tester,
    ) async {
      var attempts = 0;
      await tester.pumpWidget(
        _host(
          provider,
          EmployeeEncashmentFormModal.edit(
            initialDetails: details,
            loadEncashableForEdit: () async {
              attempts++;
              if (attempts == 1) {
                throw ApiException(message: 'No earned leave policy');
              }
              return _encashable();
            },
          ),
          onPopped: (_) {},
        ),
      );
      await _open(tester);

      expect(find.text('No earned leave policy'), findsOneWidget);
      expect(find.text('Save Changes'), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('No earned leave policy'), findsNothing);
      expect(find.text('Save Changes'), findsOneWidget);
    });
  });
}
