import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/leaveManagement/my_leave_request_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_request_form_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import 'package:nexora/screens/leaveManagement/modals/my_leave_request_form_modal.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

class _FakeRepository implements MyLeaveRequestRepository {
  @override
  Future<MyLeaveRequestUtilsResponse> fetchUtils({
    bool staticData = false,
    int? companyId,
    bool leave = false,
    String? leaveSearch,
    Map<String, dynamic>? leavePageParams,
  }) async {
    return const MyLeaveRequestUtilsResponse(
      companies: [],
      statuses: {},
      leavePolicies: UtilsPaginatedList(
        count: 1,
        next: null,
        results: [
          EmployeeLeaveEligiblePolicyModel(
            id: 1,
            leaveType: 'Casual Leave',
            termsAndConditions: '1. Eligibility',
            leaveDaysPerYear: 10,
            allowDocumentUpload: false,
            allowPreviousDate: false,
          ),
        ],
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _host(Widget modal, {required void Function(Object?) onPopped}) {
  return ChangeNotifierProvider(
    create: (_) => MyLeaveRequestFormProvider(repository: _FakeRepository()),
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

void main() {
  const company = EmployeeLeaveCompanyModel(
    id: 1,
    name: 'Alpha',
    shortName: 'A',
  );

  testWidgets('create form renders and refuses an empty submit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Object? popped = 'unset';
    await tester.pumpWidget(
      _host(
        const MyLeaveRequestFormModal.create(
          companies: [company],
          defaultCompanyId: 1,
        ),
        onPopped: (value) => popped = value,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Create Leave Request'), findsWidgets);
    // Required-field labels are rendered as rich text ("Label *").
    expect(find.text('Leave Policy *', findRichText: true), findsOneWidget);
    expect(find.text('Start Date *', findRichText: true), findsOneWidget);
    expect(find.text('End Date *', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.widgetWithText(ElevatedButton, 'Create Leave Request'),
    );
    await tester.pump();

    // Validation failed, so the modal is still open and nothing was popped.
    expect(find.text('Requested duration (working days)'), findsOneWidget);
    expect(popped, 'unset');

    // Let the validation toast's auto-dismiss timer run out.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('edit form shows the fixed policy and prefilled fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final details = EmployeeLeaveRequestDetailModel.fromJson({
      'id': 7,
      'employee': {'employee_id': 'E1', 'employee_full_name': 'Ava Rahman'},
      'leave_policy': {
        'id': 1,
        'leave_type': 'Casual Leave',
        'leave_days_per_year': 10,
        'terms_and_conditions': '1. Eligibility',
        'allow_document_upload': false,
        'allow_previous_date': true,
      },
      'leave_start_date': '2026-09-30',
      'leave_end_date': '2026-09-30',
      'leave_days': 1,
      'leave_reason': 'Personal work',
      'status': 'Pending',
      'documents': [],
      'can_update': true,
      'can_cancel': true,
    });

    await tester.pumpWidget(
      _host(
        MyLeaveRequestFormModal.edit(
          leaveRequestId: 7,
          initialDetails: details,
        ),
        onPopped: (_) {},
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Leave Request #7'), findsOneWidget);
    expect(find.text('LEAVE TYPE'), findsOneWidget);
    expect(find.text('Casual Leave'), findsOneWidget);
    expect(find.text('30/09/2026'), findsNWidgets(2));
    expect(find.text('Personal work'), findsOneWidget);
    expect(find.text('View Policy Terms'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // The fake's policy refuses days already gone.
  for (final (name, offset, kept) in [
    ('a day ahead stays once the policy is picked', 5, true),
    ('a past day is cleared by a policy that refuses it', -5, false),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final day = DateUtils.addDaysToDate(
        DateUtils.dateOnly(DateTime.now()),
        offset,
      );
      final shown =
          '${'${day.day}'.padLeft(2, '0')}/'
          '${'${day.month}'.padLeft(2, '0')}/${day.year}';

      await tester.pumpWidget(
        _host(
          MyLeaveRequestFormModal.create(
            companies: const [company],
            defaultCompanyId: 1,
            initialDate: day,
          ),
          onPopped: (_) {},
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // Filled from the start, and locked until there is a policy.
      expect(find.text(shown), findsNWidgets(2));
      for (final field in tester.widgetList<CustomTextFormField>(
        find.ancestor(
          of: find.text(shown),
          matching: find.byType(CustomTextFormField),
        ),
      )) {
        expect(field.enabled, isFalse);
      }

      await tester.tap(find.textContaining('Select Leave').first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Casual Leave').last);
      await tester.pumpAndSettle();

      expect(find.text(shown), kept ? findsNWidgets(2) : findsNothing);
    });
  }
}
