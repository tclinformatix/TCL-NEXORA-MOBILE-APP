import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/offboarding/offboarding_common_models.dart';
import 'package:nexora/models/offboarding/offboarding_policy_models.dart';
import 'package:nexora/models/offboarding/resignation_models.dart';
import 'package:nexora/models/offboarding/termination_models.dart';

import '../helpers/offboarding_fixtures.dart';

void main() {
  group('common', () {
    test('ids and amounts are read from numbers or strings', () {
      expect(offboardingInt('12'), 12);
      expect(offboardingInt(12), 12);
      expect(offboardingInt(12.0), 12);
      expect(offboardingInt(null, 3), 3);
      expect(offboardingMoney('1500.50'), 1500.5);
      expect(offboardingMoney(20), 20.0);
      expect(offboardingMoney(null), isNull);
      expect(offboardingMoney('x'), isNull);
    });

    test('blank text is no text', () {
      expect(offboardingNullableString('  '), isNull);
      expect(offboardingNullableString(null), isNull);
      expect(offboardingNullableString(' hi '), 'hi');
    });

    test('a choice map keeps the backend\'s order', () {
      final map = offboardingLabelMap({'b': 'Bee', 'a': 'Ay'});
      expect(map.keys, ['b', 'a']);
      expect(offboardingLabelMap(null), isEmpty);
    });

    test('a status shows the utils label, else the built-in one', () {
      expect(offboardingStatusLabel('pending'), 'Pending');
      expect(
        offboardingStatusLabel('pending', {'pending': 'Awaiting'}),
        'Awaiting',
      );
      expect(offboardingStatusLabel('odd'), 'odd');
      expect(offboardingStatusLabel(''), '—');
    });

    test('a file name is the last segment of its URL', () {
      expect(
        offboardingFileName('https://x.test/media/letters/resign.pdf'),
        'resign.pdf',
      );
      expect(offboardingFileName(null), isNull);
    });

    test('dates go to the API as yyyy-MM-dd', () {
      expect(offboardingApiDate(DateTime(2026, 3, 9)), '2026-03-09');
    });

    test('an employee option labels itself with its name and code', () {
      final employee = OffboardingEmployeeOption.fromJson({
        'employee_id': 'EMP-001',
        'employee_first_name': 'Jane',
        'employee_middle_name': '',
        'employee_last_name': 'Doe',
        'employee_department__name': 'Kitchen',
        'employee_designation__title': 'Cook',
      });
      expect(employee.fullName, 'Jane Doe');
      expect(employee.label, 'Jane Doe (EMP-001)');
      expect(employee.departmentName, 'Kitchen');
      expect(employee.designationTitle, 'Cook');
      expect(
        const OffboardingEmployeeOption(employeeId: 'EMP-9').label,
        'EMP-9',
      );
    });

    test('a row\'s employee shows name and code, or whichever it has', () {
      final employee = OffboardingEmployeeModel.fromJson(
        offboardingEmployeeJson(),
      );
      expect(employee.displayName, 'Jane Doe (EMP-001)');
      expect(employee.status, 'Active');
      expect(employee.department, 'Kitchen');
      expect(OffboardingEmployeeModel.fromJson(const {}).displayName, '');
      expect(
        OffboardingEmployeeModel.fromJson({'employee_id': 'EMP-2'}).displayName,
        'EMP-2',
      );
    });

    test('a notice policy labels its days and spots payment in lieu', () {
      final standard = OffboardingNoticePolicyOption.fromJson({
        'id': 3,
        'notice_period_name': 'Standard',
        'notice_period_days': 30,
      });
      expect(standard.label, 'Standard (30 Days)');
      expect(standard.isPaymentInLieu, isFalse);

      const oneDay = OffboardingNoticePolicyOption(
        id: 4,
        name: 'Payment in Lieu',
        days: 1,
      );
      expect(oneDay.label, 'Payment in Lieu (1 Day)');
      expect(oneDay.isPaymentInLieu, isTrue);
    });

    test('page info falls back to a single page', () {
      final page = OffboardingPageInfo.fromJson({'count': 3});
      expect(page.count, 3);
      expect(page.totalPages, 1);
      expect(page.currentPage, 1);
      expect(page.pageSize, 20);
    });
  });

  group('resignation', () {
    test('utils carry the companies and both choice maps', () {
      final utils = ResignationUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
        ],
        'resignation_reason': {'personal_reasons': 'Personal Reasons'},
        'status': {'draft': 'Draft'},
      });
      expect(utils.companies.single.id, 7);
      expect(utils.reasons['personal_reasons'], 'Personal Reasons');
      expect(utils.statuses['draft'], 'Draft');
      expect(utils.policies, isNull);
      expect(utils.employees, isNull);
    });

    test('a policy lookup is read as a page', () {
      final utils = ResignationUtilsResponse.fromJson({
        'resignation_policy': {
          'count': 1,
          'next': null,
          'results': [
            {
              'id': 3,
              'notice_period_name': 'Standard',
              'notice_period_days': 30,
            },
          ],
        },
      });
      expect(utils.policies!.results.single.label, 'Standard (30 Days)');
    });

    test('a list row carries the employee and the dates', () {
      final item = ResignationListItemModel.fromJson(
        resignationJson(id: 5, createdByHr: true),
      );
      expect(item.id, 5);
      expect(item.employee.fullName, 'Jane Doe');
      expect(item.status, 'draft');
      expect(item.noticePeriodTypeId, 3);
      expect(item.submissionDate, DateTime(2026, 10, 20));
      expect(item.lastWorkingDay, DateTime(2026, 11, 24));
      expect(item.createdByHr, isTrue);
      expect(item.canEdit, isTrue);
      expect(item.reasonLabel, 'Personal Reasons');
    });

    test('a row without a display falls back to the key', () {
      final item = ResignationListItemModel.fromJson({
        'id': 1,
        'resignation_reason': 'other',
      });
      expect(item.reasonLabel, 'other');
      expect(item.noticePeriodTypeId, isNull);
      expect(item.canEdit, isFalse);
    });

    test('the list response keeps the page and the rows', () {
      final response = ResignationListResponse.fromJson({
        'count': 2,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 20,
        'results': [resignationJson(id: 2), resignationJson(id: 1)],
      });
      expect(response.page.count, 2);
      expect(response.results.map((r) => r.id), [2, 1]);
    });

    test('a detail carries the company, the notice and the flags', () {
      final detail = ResignationDetailModel.fromJson(
        resignationDetailJson(
          id: 9,
          payment: '2500.00',
          letter: 'https://x.test/media/resign.pdf',
        ),
      );
      expect(detail.id, 9);
      expect(detail.companyId, 7);
      expect(detail.reasonDetails, 'Moving to another city');
      expect(detail.noticePeriodStartDate, DateTime(2026, 10, 25));
      expect(detail.paymentInLieuAmount, 2500.0);
      expect(detail.letterFileName, 'resign.pdf');
      expect(detail.employeeComments, 'Happy to hand over');
      expect(detail.canEdit && detail.canCancel && detail.canSubmit, isTrue);
    });

    test('the agreed days win over the standard ones', () {
      expect(
        ResignationDetailModel.fromJson(
          resignationDetailJson(actualDays: 0),
        ).effectiveNoticeDays,
        0,
      );
      expect(
        ResignationDetailModel.fromJson(
          resignationDetailJson(actualDays: null),
        ).effectiveNoticeDays,
        30,
      );
    });

    test('an amount of none stays none (the web hid it, the app does not)', () {
      final detail = ResignationDetailModel.fromJson(resignationDetailJson());
      expect(detail.paymentInLieuAmount, isNull);
      expect(detail.letterUrl, isNull);
    });

    test('create sends only what was filled in', () {
      final fields = ResignationFormData(
        employeeId: 'EMP-001',
        reason: 'personal_reasons',
        policyId: 3,
        noticeDays: 30,
        startDate: DateTime(2026, 10, 25),
      ).toFields(isUpdate: false);

      expect(fields, {
        'employee': 'EMP-001',
        'resignation_reason': 'personal_reasons',
        'notice_period_type': '3',
        'actual_notice_period_days': '30',
        'notice_period_start_date': '2026-10-25',
      });
    });

    test('the self-service payload has no employee', () {
      final fields = ResignationFormData(
        reason: 'other',
        reasonDetails: 'Family',
        policyId: 3,
        noticeDays: 30,
        startDate: DateTime(2026, 10, 25),
        employeeComments: 'Thanks',
        paymentInLieu: 100,
      ).toFields(isUpdate: false);

      expect(fields.containsKey('employee'), isFalse);
      expect(fields['reason_details'], 'Family');
      expect(fields['employee_comments'], 'Thanks');
      expect(fields['payment_in_lieu_amount'], '100.00');
    });

    test('update never sends the employee and clears what was emptied', () {
      final fields = ResignationFormData(
        employeeId: 'EMP-001',
        reason: 'personal_reasons',
        policyId: 3,
        noticeDays: 0,
        startDate: DateTime(2026, 10, 25),
      ).toFields(isUpdate: true);

      expect(fields.containsKey('employee'), isFalse);
      expect(fields['actual_notice_period_days'], '0');
      expect(fields['reason_details'], '');
      expect(fields['employee_comments'], '');
      expect(fields['payment_in_lieu_amount'], '');
    });
  });

  group('termination', () {
    test('utils carry every choice map', () {
      final utils = TerminationUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions'},
        ],
        'termination_type': {'mutual_agreement': 'Mutual Agreement'},
        'termination_reason': {'misconduct': 'Misconduct'},
        'initiated_by': {'management': 'Management'},
        'status': {'draft': 'Draft'},
      });
      expect(utils.choices.types['mutual_agreement'], 'Mutual Agreement');
      expect(utils.choices.reasons['misconduct'], 'Misconduct');
      expect(utils.choices.initiatedBy['management'], 'Management');
      expect(utils.choices.isEmpty, isFalse);
      expect(TerminationChoices.empty.isEmpty, isTrue);
    });

    test('mutual types are the agreed kinds', () {
      expect(isTerminationMutualType('mutual_agreement'), isTrue);
      expect(isTerminationMutualType('early_retirement'), isTrue);
      expect(isTerminationMutualType('voluntary_redundancy'), isTrue);
      expect(isTerminationMutualType('some_mutual_thing'), isTrue);
      expect(isTerminationMutualType('termination_by_company'), isFalse);
      expect(isTerminationMutualType(null), isFalse);
      expect(isTerminationMutualType(''), isFalse);
    });

    test('a list row carries the type, reason and dates', () {
      final item = TerminationListItemModel.fromJson(
        terminationJson(id: 4, status: 'pending'),
      );
      expect(item.id, 4);
      expect(item.typeLabel, 'Termination by Company');
      expect(item.reasonLabel, 'Performance Issues');
      expect(item.initiatedByLabel, 'HR Department');
      expect(item.initiationDate, DateTime(2026, 10, 20));
      expect(item.lastWorkingDay, DateTime(2026, 11, 24));
      expect(item.effectiveDate, DateTime(2026, 11, 25));
    });

    test('a detail carries the amounts, the agreement and the flags', () {
      final detail = TerminationDetailModel.fromJson(
        terminationDetailJson(
          type: 'mutual_agreement',
          typeDisplay: 'Mutual Agreement',
          agreement: true,
          settlement: '15000.00',
        ),
      );
      expect(detail.isMutual, isTrue);
      expect(detail.settlementAmount, 15000.0);
      expect(detail.employeeAgreement, isTrue);
      expect(detail.employeeAgreementDate, isNotNull);
      expect(detail.initiatedByUser, 'hr.admin');
      expect(detail.effectiveDate, DateTime(2026, 11, 25));
      expect(detail.canCancel, isTrue);
    });

    test('a company termination is not mutual and has no amounts', () {
      final detail = TerminationDetailModel.fromJson(terminationDetailJson());
      expect(detail.isMutual, isFalse);
      expect(detail.settlementAmount, isNull);
      expect(detail.letterFileName, isNull);
      expect(detail.supportingDocumentFileName, isNull);
    });

    test('create sends the choices and leaves the unset ones out', () {
      final fields = TerminationFormData(
        employeeId: 'EMP-001',
        type: 'termination_by_company',
        reason: 'performance_issues',
        initiatedBy: 'hr_department',
        policyId: 3,
        startDate: DateTime(2026, 10, 25),
      ).toFields(isUpdate: false);

      expect(fields, {
        'employee': 'EMP-001',
        'termination_type': 'termination_by_company',
        'termination_reason': 'performance_issues',
        'initiated_by': 'hr_department',
        'notice_period_type': '3',
        'notice_period_start_date': '2026-10-25',
        'employee_agreement': 'false',
      });
    });

    test('a mutual termination sends the settlement and the agreement', () {
      final fields = TerminationFormData(
        employeeId: 'EMP-001',
        type: 'mutual_agreement',
        reason: 'other',
        initiatedBy: 'management',
        reasonDetails: 'Agreed',
        policyId: 3,
        noticeDays: 15,
        startDate: DateTime(2026, 10, 25),
        paymentInLieu: 500,
        settlementAmount: 15000,
        employeeAgreement: true,
        employeeComments: 'Fine',
      ).toFields(isUpdate: false);

      expect(fields['actual_notice_period_days'], '15');
      expect(fields['payment_in_lieu_amount'], '500.00');
      expect(fields['settlement_amount'], '15000.00');
      expect(fields['employee_agreement'], 'true');
      expect(fields['reason_details'], 'Agreed');
      expect(fields['employee_comments'], 'Fine');
    });

    test('update never sends the employee and clears what was emptied', () {
      final fields = TerminationFormData(
        employeeId: 'EMP-001',
        type: 'termination_by_company',
        reason: 'performance_issues',
        initiatedBy: 'hr_department',
        policyId: 3,
        startDate: DateTime(2026, 10, 25),
      ).toFields(isUpdate: true);

      expect(fields.containsKey('employee'), isFalse);
      for (final key in [
        'actual_notice_period_days',
        'payment_in_lieu_amount',
        'settlement_amount',
        'reason_details',
        'employee_comments',
      ]) {
        expect(fields[key], '', reason: key);
      }
    });

    test('the details route can carry no company', () {
      const args = TerminationDetailsArgs(terminationId: 4);
      expect(args.companyId, isNull);
      expect(
        const TerminationDetailsArgs(terminationId: 4, companyId: 7).companyId,
        7,
      );
    });
  });

  group('policy', () {
    test('a resignation policy counts its resignations', () {
      final policy = OffboardingPolicyModel.fromJson(
        policyJson(id: 1, linked: 3),
      );
      expect(policy.linkedCount, 3);
      expect(policy.name, 'Standard');
      expect(policy.companyId, 7);
      expect(policy.companyName, 'Tanvir Constructions');
      expect(policy.daysLabel, '30 Days');
      expect(policy.description, 'The usual one month');
    });

    test('a termination policy counts its terminations', () {
      final policy = OffboardingPolicyModel.fromJson(
        policyJson(id: 1, linked: 2, termination: true),
      );
      expect(policy.linkedCount, 2);
    });

    test('a policy with no description or count has none', () {
      final policy = OffboardingPolicyModel.fromJson({
        'id': 1,
        'notice_period_name': 'Instant',
        'notice_period_days': 1,
        'description': '  ',
      });
      expect(policy.description, isNull);
      expect(policy.linkedCount, 0);
      expect(policy.daysLabel, '1 Day');
    });

    test('the list response keeps the page and the rows', () {
      final response = OffboardingPolicyListResponse.fromJson({
        'count': 2,
        'results': [policyJson(id: 2), policyJson(id: 1)],
      });
      expect(response.page.count, 2);
      expect(response.results.map((p) => p.id), [2, 1]);
    });

    test('utils carry only the companies', () {
      final utils = OffboardingPolicyUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions'},
          {'id': 8, 'name': 'Tanvir Textiles'},
        ],
      });
      expect(utils.companies.map((c) => c.id), [7, 8]);
    });
  });
}
