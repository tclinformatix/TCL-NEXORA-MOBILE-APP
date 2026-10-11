import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/investmentManagement/investment_models.dart';
import 'package:nexora/providers/investmentManagementProviders/investment_employee_source.dart';
import 'package:nexora/screens/investmentManagement/modals/investment_form_modal.dart';
import 'package:nexora/screens/investmentManagement/utils/investment_widgets.dart';
import 'package:toastification/toastification.dart';

const _types = {'Stocks': 'Stocks (Equities)', 'Bonds': 'Bonds (Fixed Income)'};

InvestmentDetailModel _details({
  String fiscalYear = '2026',
  String investmentDate = '2026-09-30',
  String? document,
}) {
  return InvestmentDetailModel.fromJson({
    'id': 4,
    'employee_details': {
      'employee_id': 'TCL10105',
      'employee_full_name': 'Md. Sakib Sami',
    },
    'fiscal_year': fiscalYear,
    'investment_type': 'Stocks',
    'investment_type_display': 'Stocks (Equities)',
    'investment_amount': '1500.00',
    'investment_description': 'Blue chips',
    'investment_date': investmentDate,
    'maturity_date': '2027-09-30',
    'investment_document': document,
    'declaration_status': 'Draft',
  });
}

/// Serves a company and no employees; only what the form needs.
class _FakeSource extends ChangeNotifier implements InvestmentEmployeeSource {
  final List<int> loadedCompanies = [];

  @override
  List<InvestmentCompanyModel> get companies => const [
    InvestmentCompanyModel(id: 1, name: 'Tanvir Constructions Limited'),
    InvestmentCompanyModel(id: 2, name: 'Second Company'),
  ];

  @override
  List<InvestmentEmployeeOptionModel> get formEmployees => const [];
  @override
  bool get formEmployeesLoading => false;
  @override
  bool get formEmployeesHasMore => false;
  @override
  bool get formEmployeesLoadingMore => false;

  @override
  Future<void> loadFormEmployees({required int companyId}) async {
    loadedCompanies.add(companyId);
  }

  @override
  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  }) async {}

  @override
  Future<void> loadMoreFormEmployees({required int companyId}) async {}

  @override
  void clearFormEmployees() {}
}

/// Hosts a button that opens [modal] as a bottom sheet and records what the
/// sheet pops with.
class _Host extends StatefulWidget {
  final Widget modal;

  const _Host({required this.modal});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  InvestmentFormData? result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final popped = await showModalBottomSheet<InvestmentFormData>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (_) => widget.modal,
            );
            setState(() => result = popped);
          },
          child: const Text('Open'),
        ),
      ),
    );
  }
}

Future<void> _open(WidgetTester tester, Widget modal) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(home: _Host(modal: modal)),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

InvestmentFormData? _result(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).result;

void main() {
  group('edit', () {
    testWidgets('prefills every field and keeps the employee out of a '
        'self-service form', (tester) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(),
        ),
      );

      expect(find.text('Edit Investment Declaration'), findsOneWidget);
      expect(find.text('1500.00'), findsOneWidget);
      expect(find.text('Blue chips'), findsOneWidget);
      expect(find.text('30 Sep 2026'), findsOneWidget);
      expect(find.text('30 Sep 2027'), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
      // Nothing to pick: a declaration's employee can't change.
      expect(find.text('Select Employee'), findsNothing);
      expect(find.text('Md. Sakib Sami (TCL10105)'), findsNothing);
    });

    testWidgets('says whose declaration it is for the HR feature', (
      tester,
    ) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(),
          showEmployee: true,
        ),
      );

      expect(find.text('Md. Sakib Sami (TCL10105)'), findsOneWidget);
    });

    testWidgets('lists the document already attached', (tester) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(
            document: 'http://localhost:8000/media/statement.pdf',
          ),
        ),
      );

      expect(find.text('statement.pdf'), findsOneWidget);
      expect(find.text('Existing'), findsOneWidget);
      expect(find.text('Choose Another File'), findsOneWidget);
    });

    testWidgets('returns the edited values, never an employee', (tester) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(),
          showEmployee: true,
        ),
      );

      await tester.enterText(find.text('1500.00'), '2750.5');
      await tester.enterText(find.text('Blue chips'), '  Updated ');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Investment Declaration'), findsNothing);
      final result = _result(tester)!;
      expect(result.employeeId, isNull);
      expect(result.fiscalYear, '2026');
      expect(result.investmentType, 'Stocks');
      expect(result.amount, 2750.5);
      expect(result.investmentDate, DateTime(2026, 9, 30));
      expect(result.maturityDate, DateTime(2027, 9, 30));
      expect(result.description, 'Updated');
      expect(result.document, isNull);
    });

    testWidgets('refuses a zero amount and keeps the sheet open', (
      tester,
    ) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(),
        ),
      );

      await tester.enterText(find.text('1500.00'), '0');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Investment Declaration'), findsOneWidget);
      expect(_result(tester), isNull);
    });

    testWidgets('refuses an amount above the backend maximum', (tester) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(),
        ),
      );

      await tester.enterText(find.text('1500.00'), '100000000');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Investment Declaration'), findsOneWidget);
    });

    testWidgets('refuses an investment date outside the fiscal year or the '
        'next one', (tester) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          // 2024 is neither 2026 nor 2027.
          initialDetails: _details(investmentDate: '2024-03-01'),
        ),
      );

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Investment Declaration'), findsOneWidget);
      expect(_result(tester), isNull);
    });

    testWidgets('accepts a date in the year after the fiscal year', (
      tester,
    ) async {
      await _open(
        tester,
        InvestmentFormModal.edit(
          investmentTypes: _types,
          initialDetails: _details(investmentDate: '2027-01-15'),
        ),
      );

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(_result(tester)?.investmentDate, DateTime(2027, 1, 15));
    });
  });

  group('create', () {
    testWidgets('starts with today as the investment date', (tester) async {
      await _open(
        tester,
        const InvestmentFormModal.create(investmentTypes: _types),
      );

      expect(find.text(formatInvestmentDate(DateTime.now())), findsOneWidget);
    });

    testWidgets('self-service needs a type, amount and date before it submits', (
      tester,
    ) async {
      await _open(
        tester,
        const InvestmentFormModal.create(investmentTypes: _types),
      );

      expect(find.text('Declare Investment'), findsOneWidget);
      // No employee to pick: a declaration is always the signed-in employee's.
      expect(find.text('Select Employee'), findsNothing);
      expect(find.text('Select Company'), findsNothing);

      await tester.tap(find.text('Create Declaration'));
      await tester.pumpAndSettle();

      expect(find.text('Declare Investment'), findsOneWidget);
      expect(_result(tester), isNull);
    });

    testWidgets(
      'HR loads the default company\'s employees and needs one picked',
      (tester) async {
        final source = _FakeSource();
        await _open(
          tester,
          InvestmentFormModal.create(
            investmentTypes: _types,
            employeeSource: source,
            defaultCompanyId: 2,
          ),
        );

        expect(source.loadedCompanies, [2]);
        expect(find.text('Select Employee'), findsOneWidget);

        await tester.tap(find.text('Create Declaration'));
        await tester.pumpAndSettle();

        expect(find.text('Declare Investment'), findsOneWidget);
        expect(_result(tester), isNull);
      },
    );
  });
}
