import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'package:nexora/screens/payroll/modals/payroll_single_pay_modal.dart';
import 'package:nexora/screens/salaryAdvance/salary_advance_details_screen.dart';
import 'package:nexora/screens/salaryAdvance/utils/salary_advance_utils.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/payroll_disbursement_fixtures.dart'
    show FakePayrollDisbursementRepository;

/// What has been paid out of the 5,000 advance, by status.
String _paid(String status) => switch (status) {
  'APPROVED' => '0.00',
  'PARTIALLY_DISBURSED' => '2000.00',
  _ => '5000.00',
};

String _left(String status) => switch (status) {
  'APPROVED' => '5000.00',
  'PARTIALLY_DISBURSED' => '3000.00',
  _ => '0.00',
};

/// The advance's period has an approved payroll: it is converted to a salary
/// payment instead of being disbursed.
const _conversionJson = {
  'available': true,
  'reason': null,
  'amount': '3000.00',
  'outstanding': '3000.00',
  'undisbursed': '5000.00',
  'run': {
    'id': 9,
    'name': 'November Payroll',
    'period': 'November 2026',
    'net_salary': '60000.00',
    'amount_paid': '57000.00',
  },
};

Map<String, dynamic> _detailsJson({
  String status = 'DRAFT',
  bool canMarkAsPaid = false,
  Map<String, dynamic>? conversion,
}) => {
  'id': 105,
  'employee': 'TCL10125',
  'employee_name': 'Ahsanul',
  'employee_full_name': 'Ahsanul Amin Shanto',
  'advance_amount': '5000.00',
  'advance_date': '2026-10-12',
  'recovery_start_period': 26,
  'recovery_period_name': 'November 2026',
  'recovery_installments': 2,
  'installment_amount': '2500.00',
  'total_recovered': '0.00',
  'remaining_balance': '5000.00',
  'status': status,
  'reason': 'Personal financial requirements',
  'remarks': '',
  'employee_details': {
    'employee_id': 'TCL10125',
    'employee_full_name': 'Ahsanul Amin Shanto',
    'company_name': 'Tanvir Constructions Limited',
    'designation': 'SQA999',
    'department': 'SQA',
  },
  'can_submit': status == 'DRAFT',
  'can_edit': status == 'DRAFT',
  'can_delete': status == 'DRAFT',
  'can_mark_as_paid': canMarkAsPaid,
  'disbursed_total': _paid(status),
  'outstanding_to_disburse': _left(status),
  if (conversion != null) 'conversion': conversion,
};

class _FakeRepository implements SalaryAdvanceManagementRepository {
  final String status;
  final bool canMarkAsPaid;
  final Map<String, dynamic>? conversion;
  final List<int> convertCalls = [];
  final List<Map<String, dynamic>?> convertPayments = [];

  _FakeRepository({
    this.status = 'DRAFT',
    this.canMarkAsPaid = false,
    this.conversion,
  });

  @override
  Future<SalaryAdvanceDetailModel> fetchDetails(int id) async =>
      SalaryAdvanceDetailModel.fromJson(
        _detailsJson(
          status: status,
          canMarkAsPaid: canMarkAsPaid,
          conversion: conversion,
        ),
      );

  @override
  Future<SalaryAdvanceConvertResult> convertToSalaryPayment(
    int id, {
    Map<String, dynamic>? payment,
  }) async {
    convertCalls.add(id);
    convertPayments.add(payment);
    return SalaryAdvanceConvertResult.fromJson({
      'advance_id': id,
      'status': 'CONVERTED',
      'converted_amount': '3000.00',
      'left_on_advance': '0.00',
      'note': null,
    });
  }

  @override
  Future<SalaryAdvanceEmployeeStatistics> fetchEmployeeStatistics(
    int advanceId,
  ) async => SalaryAdvanceEmployeeStatistics.fromJson({
    'employee': {
      'employee_id': 'TCL10125',
      'employee_full_name': 'Ahsanul Amin Shanto',
      'company_id': 1,
    },
    'current_advance': {
      'id': 105,
      'advance_amount': 5000.0,
      'recovery_installments': 2,
      'installment_amount': 2500.0,
      'total_recovered': 2500.0,
      'remaining_balance': 2500.0,
      'status': 'DISBURSED',
      'period_breakdown': [
        {
          'pay_period_id': 26,
          'pay_period_name': 'November 2026',
          'status': 'past',
          'collected': 2500.0,
          'due': 0.0,
          'voucher': {
            'voucher_no': 'JV-2026-000010',
            'journal_entry_id': 'je-9',
            'status': 'POSTED',
          },
        },
        {
          'pay_period_id': 27,
          'pay_period_name': 'December 2026',
          'status': 'future',
          'collected': 0.0,
          'due': 2500.0,
          'is_estimated': true,
        },
      ],
    },
    'other_advances': [
      {
        'id': 98,
        'advance_date': '2026-10-08',
        'advance_amount': 25000.0,
        'recovery_installments': 1,
        'installment_amount': 25000.0,
        'recovered_amount': 0.0,
        'remaining_balance': 25000.0,
        'recovered_percentage': 0.0,
        'is_settled': false,
        'status': 'DISBURSED',
        'status_display': 'Disbursed',
      },
    ],
    'summary': {
      'advance_count': 2,
      'total_taken': 30000.0,
      'total_recovered': 2500.0,
      'total_outstanding': 27500.0,
    },
  });

  @override
  Future<SalaryAdvanceDisbursementsModel> fetchDisbursements(
    int advanceId,
  ) async => SalaryAdvanceDisbursementsModel.fromJson({
    'id': 105,
    'status': status,
    'approved_amount': '5000.00',
    'disbursed_total': _paid(status),
    'outstanding_to_disburse': _left(status),
    'disbursements': status == 'APPROVED'
        ? <dynamic>[]
        : [
            {
              'id': 13,
              'disbursed_amount': _paid(status),
              'disbursement_date': '2026-10-12',
              'payment_method': 'CHEQUE',
              'status': 'POSTED',
              'cheque_number': '7164544',
              'cheque_date': '2026-10-12',
              'voucher': {
                'voucher_no': 'BPV-2610-0010',
                'journal_entry_id': 'je-1',
                'status': 'SUBMITTED',
              },
            },
          ],
  });

  @override
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async => SalaryAdvanceApplicationTemplates.fromJson({
    'enforce_default': false,
    'templates': [
      {'id': 3, 'name': 'Standard', 'is_default': true},
      {'id': 5, 'name': 'Short Form', 'is_default': false},
    ],
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissionsRepository implements PermissionsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissionsProvider extends PermissionsProvider {
  final Set<String> denied;

  _FakePermissionsProvider({this.denied = const {}})
    : super(repository: _FakePermissionsRepository());

  @override
  String? get loadedUserId => 'tester';

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed: !denied.contains(request.action),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

Future<void> _open(
  WidgetTester tester, {
  _FakeRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? _FakeRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<SalaryAdvanceManagementRepository>.value(value: repo),
        // The pay window of a conversion reads payroll's settings.
        Provider<PayrollDisbursementRepository>.value(
          value: FakePayrollDisbursementRepository(),
        ),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: _FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => SalaryAdvanceManagementProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: const SalaryAdvanceDetailsScreen(
            args: SalaryAdvanceDetailsArgs(advanceId: 105, companyId: 1),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the advance, who it is for and its actions', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);
    expect(find.text('Advance Details'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Tanvir Constructions Limited'), findsOneWidget);
    // Edit / submit / delete / audit history for a draft, all permitted.
    expect(find.byType(ExpandableFab), findsOneWidget);
    // Not approved yet, so there is nothing to disburse.
    expect(find.byTooltip('Disburse'), findsNothing);
  });

  testWidgets('without the view permission it explains instead of loading', (
    tester,
  ) async {
    await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Salary Advance #105'), findsNothing);
    expect(find.byType(ExpandableFab), findsNothing);
  });

  testWidgets('a draft can only be changed by someone allowed to', (
    tester,
  ) async {
    await _open(
      tester,
      denied: {
        PermissionAction.update,
        PermissionAction.delete,
        PermissionAction.submit,
        PermissionAction.auditView,
      },
    );

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.byType(ExpandableFab), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('the recovery tab lists the schedule and its voucher', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.text('Recovery'));
    await tester.pumpAndSettle();

    expect(find.text('Recovery Breakdown'), findsOneWidget);
    expect(find.textContaining('November 2026'), findsWidgets);
    expect(find.text('Recovered'), findsWidgets);
    expect(find.text('projected'), findsOneWidget);
    expect(find.text('JV-2026-000010'), findsOneWidget);
  });

  testWidgets('the disbursements tab shows the cheque and offers to void', (
    tester,
  ) async {
    await _open(tester, repository: _FakeRepository(status: 'DISBURSED'));

    await tester.tap(find.text('Disbursements'));
    await tester.pumpAndSettle();

    expect(find.text('Cheque'), findsOneWidget);
    expect(find.textContaining('Cheque #7164544'), findsOneWidget);
    expect(find.text('BPV-2610-0010'), findsOneWidget);
    expect(find.text('Awaiting posting'), findsOneWidget);
    expect(find.text('Void'), findsOneWidget);
  });

  testWidgets(
    'an approved advance with no payout says so and offers Disburse',
    (tester) async {
      await _open(
        tester,
        repository: _FakeRepository(status: 'APPROVED', canMarkAsPaid: true),
      );

      expect(find.byTooltip('Disburse'), findsOneWidget);

      await tester.tap(find.text('Disbursements'));
      await tester.pumpAndSettle();

      expect(find.text('Nothing has been disbursed yet'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Disburse'));
      await tester.pumpAndSettle();

      expect(find.text('Disburse Salary Advance'), findsOneWidget);
      expect(find.textContaining('Still to disburse'), findsOneWidget);
    },
  );

  testWidgets(
    'an advance whose payroll is approved is converted, not disbursed',
    (tester) async {
      final repo = _FakeRepository(
        status: 'APPROVED',
        // The server withholds can_mark_as_paid for it.
        canMarkAsPaid: false,
        conversion: _conversionJson,
      );
      await _open(tester, repository: repo);

      expect(find.byTooltip('Disburse'), findsNothing);
      expect(
        find.textContaining('was approved before this advance'),
        findsOneWidget,
      );
      expect(find.textContaining('November Payroll'), findsWidgets);
      // The salary owes 3,000 of the 5,000 left, and says so.
      expect(
        find.textContaining('as that is all the salary still owes'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Convert to Salary Payment'));
      await tester.pumpAndSettle();
      // The pay window: nothing is paid until it is sent from there.
      expect(find.byType(PayrollSinglePayModal), findsOneWidget);
      expect(
        find.textContaining('Payment Date', findRichText: true),
        findsWidgets,
      );
      expect(find.text('Payment Method'), findsOneWidget);
      // One salary: no letter to attach and no cheque scope.
      expect(find.text('Bank Advice'), findsNothing);
      expect(repo.convertCalls, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(PayrollSinglePayModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle();
      // The toast manager is global: let the result toast expire.
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));

      expect(repo.convertCalls, [105]);
      final payment = repo.convertPayments.single!;
      expect(payment.keys, containsAll(['payment_date', 'disbursement']));
      // Who and how much are the server's to say.
      expect(payment.keys, isNot(contains('employee_ids')));
      expect((payment['disbursement'] as Map)['method'], 'BANK');
      expect(find.byType(PayrollSinglePayModal), findsNothing);
    },
  );

  testWidgets('without the disburse permission there is no Convert either', (
    tester,
  ) async {
    await _open(
      tester,
      repository: _FakeRepository(
        status: 'APPROVED',
        conversion: _conversionJson,
      ),
      denied: {PermissionAction.disburse},
    );

    expect(find.byTooltip('Convert to Salary Payment'), findsNothing);
  });

  testWidgets(
    'a part-paid advance shows what has gone out and what is left, and can be '
    'disbursed again for the balance',
    (tester) async {
      await _open(
        tester,
        repository: _FakeRepository(
          status: 'PARTIALLY_DISBURSED',
          canMarkAsPaid: true,
        ),
      );

      expect(find.text('Partially Disbursed'), findsOneWidget);
      expect(find.text('Disbursed Amount'), findsOneWidget);
      expect(
        find.text('৳2,000.00 (৳3,000.00 left to disburse)'),
        findsOneWidget,
      );
      expect(find.byTooltip('Disburse'), findsOneWidget);

      await tester.tap(find.byTooltip('Disburse'));
      await tester.pumpAndSettle();

      // Only the balance is offered, and it opens on cash.
      expect(find.text('Still to disburse: ৳3,000.00'), findsOneWidget);
      expect(
        find.textContaining('Payroll recovers what has been disbursed'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a fully disbursed advance shows the total with nothing left', (
    tester,
  ) async {
    await _open(tester, repository: _FakeRepository(status: 'DISBURSED'));

    expect(find.text('Disbursed Amount'), findsOneWidget);
    expect(find.text('৳5,000.00'), findsWidgets);
    expect(find.textContaining('left to disburse'), findsNothing);
  });

  testWidgets('without the disburse permission there is no Disburse or Void', (
    tester,
  ) async {
    await _open(
      tester,
      repository: _FakeRepository(status: 'APPROVED', canMarkAsPaid: true),
      denied: {PermissionAction.disburse},
    );

    expect(find.byTooltip('Disburse'), findsNothing);
  });

  testWidgets('the history tab lists the employee\'s other advances', (
    tester,
  ) async {
    await _open(tester);

    // The tab bar scrolls; on a phone the fourth tab starts off-screen.
    await tester.ensureVisible(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Salary Advance #98'), findsOneWidget);
    expect(find.text('Advances Taken'), findsOneWidget);
    expect(find.text('Excludes the advance shown above'), findsOneWidget);
  });
}
