import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/investmentManagement/investment_models.dart';

void main() {
  group('InvestmentUtilsResponse', () {
    test('parses the static utils', () {
      final utils = InvestmentUtilsResponse.fromJson({
        'companies': [
          {
            'id': 1,
            'name': 'Tanvir Constructions Limited',
            'short_name': 'TCL',
          },
        ],
        'investment_type': {
          'Stocks': 'Stocks (Equities)',
          'Mutual Funds': 'Mutual Funds',
        },
        'declaration_status': {'Draft': 'Draft', 'Pending': 'Pending'},
      });

      expect(utils.companies.single.name, 'Tanvir Constructions Limited');
      expect(utils.companies.single.shortName, 'TCL');
      expect(utils.investmentTypes.keys, ['Stocks', 'Mutual Funds']);
      expect(utils.investmentTypes['Stocks'], 'Stocks (Equities)');
      expect(utils.declarationStatuses['Pending'], 'Pending');
      expect(utils.employees, isNull);
    });

    test('parses the paginated employee lookup', () {
      final utils = InvestmentUtilsResponse.fromJson({
        'employees': {
          'count': 353,
          'next':
              'http://localhost:8000/utils/?employee=true&employees_page=2&company_id=1',
          'results': [
            {
              'employee_id': 'TCL99999',
              'employee_first_name': 'TCL',
              'employee_middle_name': 'Informatix',
              'employee_last_name': 'Ltd Admin',
              'employee_department__name': 'test 4',
              'employee_designation__title': 'test-1',
            },
          ],
        },
      });

      final employees = utils.employees!;
      expect(employees.count, 353);
      expect(employees.hasMore, isTrue);
      // The page param keeps the name the backend gave it.
      expect(employees.nextPageQueryParams, {
        'employee': 'true',
        'employees_page': '2',
        'company_id': '1',
      });
      final employee = employees.results.single;
      expect(employee.displayName, 'TCL Informatix Ltd Admin (TCL99999)');
      expect(employee.departmentName, 'test 4');
      expect(employee.designationTitle, 'test-1');
    });

    test('tolerates a missing body', () {
      final utils = InvestmentUtilsResponse.fromJson(const {});
      expect(utils.companies, isEmpty);
      expect(utils.investmentTypes, isEmpty);
      expect(utils.declarationStatuses, isEmpty);
    });
  });

  group('InvestmentListResponse', () {
    test('parses a page of declarations', () {
      final page = InvestmentListResponse.fromJson({
        'count': 5,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 20,
        'next': null,
        'previous': null,
        'results': [
          {
            'id': 5,
            'employee_details': {
              'employee_id': 'TCL8016',
              'employee_full_name': 'Md. Uzzal Hossain',
              'employee_status': 'Active',
              'employee_department_name': 'test 4',
              'employee_designation_name': 'test-1',
            },
            'fiscal_year': '2026',
            'investment_type': 'Mutual Funds',
            'investment_type_display': 'Mutual Funds',
            'investment_amount': '1124500.00',
            'investment_date': '2026-09-30',
            'maturity_date': null,
            'declaration_status': 'Draft',
            'declaration_status_display': 'Draft',
            'declaration_date': '2026-09-30',
            'created_by_hr': true,
            'can_edit': true,
            'can_cancel': true,
          },
        ],
      });

      expect(page.count, 5);
      expect(page.pageSize, 20);
      final item = page.results.single;
      expect(item.id, 5);
      expect(item.employee.displayName, 'Md. Uzzal Hossain (TCL8016)');
      expect(item.amount, 1124500);
      expect(item.investmentDate, DateTime(2026, 9, 30));
      expect(item.maturityDate, isNull);
      expect(item.status, 'Draft');
      expect(item.createdByHr, isTrue);
      expect(item.canEdit, isTrue);
      expect(item.canCancel, isTrue);
      expect(item.typeLabel, 'Mutual Funds');
    });

    test('falls back to the type key without a display label', () {
      final item = InvestmentListItemModel.fromJson({
        'id': 1,
        'investment_type': 'Stocks',
      });
      expect(item.typeLabel, 'Stocks');
      expect(item.canEdit, isFalse);
    });
  });

  group('InvestmentDetailModel', () {
    final json = {
      'id': 4,
      'employee_details': {
        'employee_id': 'TCL10105',
        'employee_full_name': 'Md. Sakib Sami',
        'employee_status': 'Active',
        'employee_department_name': 'Information and Technology (IT)',
        'employee_designation_name': 'Junior Software Engineer',
      },
      'fiscal_year': '2026',
      'investment_type': 'Stocks',
      'investment_type_display': 'Stocks (Equities)',
      'investment_amount': '220000.00',
      'investment_description': 'fdsfsfs',
      'investment_date': '2026-09-30',
      'maturity_date': '2027-09-30',
      'days_to_maturity': 354,
      'is_matured': false,
      'investment_document':
          'http://localhost:8000/media_files/investment_documents/TCL10105/Payroll-Pay_RrhQXsO.pdf',
      'declaration_status': 'Approved',
      'declaration_status_display': 'Approved',
      'declaration_date': '2026-09-30',
      'created_by_hr': true,
      'signatory_details': {
        'success': true,
        'overall_status': 'Approved',
        'task_type': 'employee_investment',
        'task_content_type_id': 355,
        'task_object_id': '4',
        'data': {
          '1': [
            {
              'pk': 1600,
              'layer_final_status': 'Approved',
              'sequence_no': 1,
              'status': 'Approved',
              'role': 'signatory',
              'can_approve': false,
              'can_reject': false,
              'can_override_approve': false,
              'can_override_reject': true,
              'sequence_approver_informtion': {
                'id': 'TCL99999',
                'full_name': 'TCL Informatix Ltd Admin',
                'department_name': 'test 4',
                'designation_title': 'test-1',
                'comments': '',
                'layer_status': 'Approved',
              },
              'action_by_information': {
                'full_name': 'TCL Informatix Ltd Admin',
                'id': 'TCL99999',
                'department_name': 'test 4',
                'designation_title': 'test-1',
              },
              'action_at': '30-09-2026 12:19:01 PM',
              'extra_informations': {
                'original_approver_employee_id': 'TCL99999',
                'original_approver_name': 'TCL Informatix Admin',
                'original_approver_company': 'Tanvir Constructions Limited',
                'original_action_by_employee_id': 'TCL99999',
                'original_action_by_name': 'TCL Informatix Admin',
              },
            },
          ],
        },
      },
      'can_edit': false,
      'can_cancel': false,
      'can_submit': false,
    };

    test('parses the record, its document and the signatory layers', () {
      final details = InvestmentDetailModel.fromJson(json);

      expect(details.id, 4);
      expect(details.employee.designation, 'Junior Software Engineer');
      expect(details.typeLabel, 'Stocks (Equities)');
      expect(details.amount, 220000);
      expect(details.description, 'fdsfsfs');
      expect(details.maturityDate, DateTime(2027, 9, 30));
      expect(details.daysToMaturity, 354);
      expect(details.isMatured, isFalse);
      expect(details.documentFileName, 'Payroll-Pay_RrhQXsO.pdf');
      expect(details.status, 'Approved');
      expect(details.canEdit, isFalse);

      final signatories = details.signatoryDetails!;
      expect(signatories.taskType, 'employee_investment');
      expect(signatories.taskObjectId, '4');
      expect(signatories.layers.keys, [1]);
      expect(signatories.layers[1]!.single.pk, 1600);
    });

    test('keeps the optional fields null when the backend sends none', () {
      final details = InvestmentDetailModel.fromJson({
        ...json,
        'investment_description': '',
        'maturity_date': null,
        'days_to_maturity': null,
        'is_matured': null,
        'investment_document': null,
        'signatory_details': null,
      });

      expect(details.description, isNull);
      expect(details.maturityDate, isNull);
      expect(details.daysToMaturity, isNull);
      expect(details.isMatured, isNull);
      expect(details.documentUrl, isNull);
      expect(details.documentFileName, isNull);
      expect(details.signatoryDetails, isNull);
    });
  });

  group('InvestmentFormData.toFields', () {
    final data = InvestmentFormData(
      employeeId: 'AL0001',
      fiscalYear: '2026',
      investmentType: 'Stocks',
      amount: 1500,
      investmentDate: DateTime(2026, 9, 15),
      maturityDate: DateTime(2027, 9, 15),
      description: 'Blue chips',
    );

    test('create sends the employee and every set field', () {
      expect(data.toFields(isUpdate: false), {
        'employee': 'AL0001',
        'fiscal_year': '2026',
        'investment_type': 'Stocks',
        'investment_amount': '1500.00',
        'investment_date': '2026-09-15',
        'maturity_date': '2027-09-15',
        'investment_description': 'Blue chips',
      });
    });

    test(
      'create leaves out the employee when self-service, and empty extras',
      () {
        final fields = InvestmentFormData(
          fiscalYear: '2026',
          investmentType: 'Bonds',
          amount: 99.5,
          investmentDate: DateTime(2026, 1, 2),
        ).toFields(isUpdate: false);

        expect(fields, {
          'fiscal_year': '2026',
          'investment_type': 'Bonds',
          'investment_amount': '99.50',
          'investment_date': '2026-01-02',
        });
      },
    );

    test('update never sends the employee and clears what was emptied', () {
      final fields = InvestmentFormData(
        employeeId: 'AL0001',
        fiscalYear: '2026',
        investmentType: 'Stocks',
        amount: 10,
        investmentDate: DateTime(2026, 9, 15),
      ).toFields(isUpdate: true);

      expect(fields.containsKey('employee'), isFalse);
      expect(fields['maturity_date'], '');
      expect(fields['investment_description'], '');
    });
  });

  test('fiscal years run three either side of the current year', () {
    expect(investmentFiscalYearOptions(2026), [
      '2023',
      '2024',
      '2025',
      '2026',
      '2027',
      '2028',
      '2029',
    ]);
  });

  test('status labels prefer the utils map, then the built-ins', () {
    expect(
      investmentStatusLabel('Pending', {'Pending': 'Awaiting'}),
      'Awaiting',
    );
    expect(investmentStatusLabel('Approved'), 'Approved');
    expect(investmentStatusLabel('Unknown'), 'Unknown');
    expect(investmentStatusLabel(''), '—');
  });
}
