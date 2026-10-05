import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/my_encashment_request_models.dart';
import 'package:nexora/screens/leaveManagement/modals/my_encashment_request_form_modal.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

MyEncashableModel _encashable({
  bool canEncash = true,
  List<String> reasons = const [],
}) {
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
    reasons: reasons,
  );
}

Widget _host(Widget modal, {required void Function(Object?) onPopped}) {
  return ToastificationWrapper(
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
  );
}

Future<void> _open(WidgetTester tester) async {
  // Tall enough that the whole form (a lazily built sliver list) is on screen.
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  final daysField = find.byType(TextFormField).first;

  testWidgets('shows the policy, the day limit and a zero payout up front', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        MyEncashmentRequestFormModal.create(
          loadEncashable: () async => _encashable(),
        ),
        onPopped: (_) {},
      ),
    );
    await _open(tester);

    expect(find.text('Request Leave Encashment'), findsOneWidget);
    expect(find.text('Eligible'), findsOneWidget);
    expect(find.text('Max Allowed: 1 day'), findsOneWidget);
    expect(find.text('Create Request'), findsOneWidget);
    expect(find.text('৳0.00'), findsOneWidget);
    expect(
      find.text(
        'Valued at ৳4,000.00 / day. '
        'Subject to final review and tax deductions.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'an over-limit entry is flagged, priced at zero and not submitted',
    (tester) async {
      Object? popped = 'unset';
      await tester.pumpWidget(
        _host(
          MyEncashmentRequestFormModal.create(
            loadEncashable: () async => _encashable(),
          ),
          onPopped: (value) => popped = value,
        ),
      );
      await _open(tester);

      await tester.enterText(daysField, '2');
      await tester.pump();

      expect(
        find.text('Limit exceeded! You can only request up to 1 day.'),
        findsOneWidget,
      );
      expect(find.text('৳0.00'), findsOneWidget);

      await tester.tap(find.text('Create Request'));
      await tester.pump();

      // Still open, nothing returned.
      expect(find.text('Request Leave Encashment'), findsOneWidget);
      expect(popped, 'unset');
      await tester.pump(const Duration(seconds: 10));
    },
  );

  testWidgets('a valid entry prices the payout and returns days + remarks', (
    tester,
  ) async {
    Object? popped;
    await tester.pumpWidget(
      _host(
        MyEncashmentRequestFormModal.create(
          loadEncashable: () async => _encashable(),
        ),
        onPopped: (value) => popped = value,
      ),
    );
    await _open(tester);

    await tester.enterText(daysField, '1');
    await tester.enterText(find.byType(TextFormField).last, '  Medical bills ');
    await tester.pump();

    expect(find.text('৳4,000.00'), findsWidgets);
    expect(find.textContaining('Limit exceeded'), findsNothing);

    await tester.tap(find.text('Create Request'));
    await tester.pumpAndSettle();

    final result = popped as MyEncashmentFormResult;
    expect(result.numberOfDays, 1);
    expect(result.employeeComments, 'Medical bills');
  });

  testWidgets('an ineligible employee sees the reasons and cannot submit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        MyEncashmentRequestFormModal.create(
          loadEncashable: () async => _encashable(
            canEncash: false,
            reasons: ['An encashment request is already in Draft status.'],
          ),
        ),
        onPopped: (_) {},
      ),
    );
    await _open(tester);

    expect(find.text('Policy Ineligible'), findsOneWidget);
    expect(find.text('Encashment Conditions:'), findsOneWidget);
    expect(
      find.text('An encashment request is already in Draft status.'),
      findsOneWidget,
    );
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Create Request'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('edit prefills the request and keeps the day limit', (
    tester,
  ) async {
    Object? popped;
    final details = MyEncashmentDetailModel.fromJson(const {
      'id': 5,
      'number_of_days_requested': 1,
      'employee_comments': 'Test reason',
      'status': 'Draft',
      'can_edit': true,
    });
    await tester.pumpWidget(
      _host(
        MyEncashmentRequestFormModal.edit(
          initialDetails: details,
          loadEncashable: () async => _encashable(),
        ),
        onPopped: (value) => popped = value,
      ),
    );
    await _open(tester);

    expect(find.text('Edit Leave Encashment'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Test reason'), findsOneWidget);

    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    final result = popped as MyEncashmentFormResult;
    expect(result.numberOfDays, 1);
    expect(result.employeeComments, 'Test reason');
  });

  testWidgets('a failed summary load shows the error and retries', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      _host(
        MyEncashmentRequestFormModal.create(
          loadEncashable: () async {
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
    expect(find.text('Create Request'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('No earned leave policy'), findsNothing);
    expect(find.text('Create Request'), findsOneWidget);
  });
}
