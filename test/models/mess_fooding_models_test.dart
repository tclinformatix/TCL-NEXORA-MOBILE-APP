import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/messFooding/mess_fooding_common_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_config_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_entry_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_header_models.dart';

import '../helpers/mess_fooding_fixtures.dart';

void main() {
  group('common', () {
    test('ids and money are read from numbers or strings', () {
      expect(messFoodingInt('12'), 12);
      expect(messFoodingInt(12), 12);
      expect(messFoodingInt(null, 3), 3);
      expect(messFoodingDouble('1500.50'), 1500.5);
      expect(messFoodingDouble(20), 20.0);
      expect(messFoodingDouble('x', 1), 1.0);
    });

    test('a company labels itself with its short name', () {
      final company = MessFoodingCompanyModel.fromJson({
        'id': 7,
        'name': 'Tanvir Constructions',
        'short_name': 'TCL',
      });
      expect(company.label, 'Tanvir Constructions (TCL)');
      expect(const MessFoodingCompanyModel(id: 1, name: 'Solo').label, 'Solo');
    });

    test('a location labels itself with its code when it has one', () {
      final located = MessFoodingLocationOption.fromJson({
        'id': 1,
        'name': 'Head Office',
        'location_code': 'HQ',
      });
      expect(located.label, 'HQ - Head Office');
      expect(
        MessFoodingLocationOption.fromJson({'id': 2, 'name': 'Annex'}).label,
        'Annex',
      );
    });

    test('an employee option labels itself with its code and name', () {
      final employee = MessFoodingEmployeeOption.fromJson({
        'employee_id': 'EMP-001',
        'employee_first_name': 'Jane',
        'employee_middle_name': '',
        'employee_last_name': 'Doe',
        'employee_department__name': 'Kitchen',
      });
      expect(employee.fullName, 'Jane Doe');
      expect(employee.label, 'EMP-001 - Jane Doe');
      expect(employee.departmentName, 'Kitchen');
    });

    test('a pay period is open unless it says otherwise', () {
      expect(
        MessFoodingPayPeriodModel.fromJson({
          'id': 1,
          'period_name': 'July',
        }).isOpen,
        isTrue,
      );
      expect(
        MessFoodingPayPeriodModel.fromJson({
          'id': 1,
          'period_name': 'July',
          'status': 'CLOSED',
        }).isOpen,
        isFalse,
      );
    });
  });

  group('config', () {
    test('a list row carries names and the pk', () {
      final config = MessFoodingConfigModel.fromJson(
        messFoodingConfigJson(id: 4, location: 'Annex'),
      );
      expect(config.id, 4);
      expect(config.companyName, 'Tanvir Constructions');
      expect(config.locationName, 'Annex');
    });

    test('a details answer carries the ids', () {
      final detail = MessFoodingConfigDetailModel.fromJson({
        'pk': 4,
        'company_information': {
          'id': 7,
          'name': 'Tanvir Constructions',
          'short_name': 'TCL',
        },
        'location_information': {
          'id': 3,
          'company_name': 'Tanvir Constructions',
          'name': 'Annex',
        },
      });
      expect(detail.company?.id, 7);
      expect(detail.locationId, 3);
      expect(detail.locationName, 'Annex');
    });

    test('the utils answer has companies and paged locations', () {
      final utils = MessFoodingConfigUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
        ],
        'locations': {
          'count': 25,
          'next': 'http://x/util/?company_id=7&location=true&locations_page=2',
          'results': [
            {'id': 1, 'name': 'Head Office', 'location_code': 'HQ'},
          ],
        },
      });
      expect(utils.companies.single.id, 7);
      expect(utils.locations?.results.single.label, 'HQ - Head Office');
      expect(utils.locations?.hasMore, isTrue);
      expect(utils.locations?.nextPageQueryParams?['locations_page'], '2');
    });

    test('a list answer carries its page info', () {
      final list = MessFoodingConfigListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [messFoodingConfigJson(id: 1)],
      });
      expect(list.page.count, 41);
      expect(list.page.totalPages, 3);
      expect(list.page.currentPage, 2);
      expect(list.results.single.id, 1);
    });
  });

  group('header', () {
    test('a list row carries the status label and the payroll collections', () {
      final header = MessFoodingHeaderModel.fromJson(
        messFoodingHeaderJson(
          id: 2,
          status: 'Collected',
          collections: [
            payrollCollectionJson(),
            payrollCollectionJson(
              id: 2,
              amount: '1000.00',
              voucherNo: null,
              voucherStatus: null,
            ),
          ],
        ),
      );
      expect(header.status, 'Collected');
      expect(header.payrollCollections, hasLength(2));
      expect(header.collectedByPayroll, 5500);
      expect(header.unpostedVouchers, 1);
    });

    test('a collection knows its voucher state', () {
      final posted = MessFoodingPayrollCollectionModel.fromJson(
        payrollCollectionJson(),
      );
      expect(posted.hasVoucher, isTrue);
      expect(posted.isVoucherPosted, isTrue);
      expect(posted.shortfall, 500);

      final none = MessFoodingPayrollCollectionModel.fromJson(
        payrollCollectionJson(voucherNo: null, voucherStatus: null),
      );
      expect(none.hasVoucher, isFalse);
      expect(none.isVoucherPosted, isFalse);
    });

    test('a details answer carries the pay period and the workflow flags', () {
      final detail = MessFoodingHeaderDetailModel.fromJson(
        messFoodingHeaderDetailJson(id: 3, canFinalize: true, canSubmit: false),
      );
      expect(detail.id, 3);
      expect(detail.messFoodingId, 5);
      expect(detail.locationName, 'Head Office');
      expect(detail.payPeriod?.id, 9);
      expect(detail.payPeriod?.companyId, 7);
      expect(detail.payPeriod?.startDate, DateTime(2026, 7, 1));
      expect(detail.payPeriod?.endDate, DateTime(2026, 7, 31));
      expect(detail.canSubmit, isFalse);
      expect(detail.canFinalize, isTrue);
      expect(detail.title, 'Head Office — July 2026');
    });

    test('the utils answer reads the status map and the paged lists', () {
      final utils = MessFoodingHeaderUtilsResponse.fromJson({
        'status': {'DRAFT': 'Draft', 'SUBMITTED': 'Submitted'},
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
        ],
        'mess_fooding': {
          'count': 1,
          'next': null,
          'results': [
            {
              'id': 5,
              'company__name': 'Tanvir Constructions',
              'location__name': 'Head Office',
            },
          ],
        },
        'payperiods': {
          'count': 1,
          'next': null,
          'results': [
            {
              'id': 9,
              'period_name': 'July 2026',
              'start_date': '2026-07-01',
              'end_date': '2026-07-31',
            },
          ],
        },
      });
      expect(utils.statuses.map((s) => s.value), ['DRAFT', 'SUBMITTED']);
      expect(utils.statuses.first.label, 'Draft');
      expect(utils.messFoodings?.results.single.label, 'Head Office');
      expect(utils.payPeriods?.results.single.periodName, 'July 2026');
      expect(utils.payPeriods?.results.single.endDate, DateTime(2026, 7, 31));
    });

    test('a utils answer without the lists leaves them null', () {
      final utils = MessFoodingHeaderUtilsResponse.fromJson({});
      expect(utils.messFoodings, isNull);
      expect(utils.payPeriods, isNull);
      expect(utils.statuses, isEmpty);
    });
  });

  group('entries', () {
    test('a disbursement row is read with its date and amount', () {
      final item = MessFoodingDisbursementModel.fromJson(
        disbursementJson(id: 3, date: '2026-07-12', amount: '2500.50'),
      );
      expect(item.id, 3);
      expect(item.date, DateTime(2026, 7, 12));
      expect(item.amount, 2500.5);
      expect(item.headerStatus, 'Draft');
    });

    test('a disbursement list carries the grand total', () {
      final list = MessFoodingDisbursementListResponseModel.fromJson({
        'count': 1,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 20,
        'results': [disbursementJson(id: 1)],
        'grand_total_credited': '15000.00',
      });
      expect(list.grandTotalCredited, 15000);
    });

    test('a collection row is read with the employee and the amount', () {
      final item = MessFoodingCollectionModel.fromJson(collectionJson(id: 8));
      expect(item.employeeName, 'Jane Doe');
      expect(item.employeeId, 'EMP-001');
      expect(item.amount, 150);
    });

    test('a collection list carries the three totals', () {
      final list = MessFoodingCollectionListResponseModel.fromJson({
        'count': 1,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 20,
        'results': [collectionJson(id: 1)],
        'grand_total_credited': '15000.00',
        'grand_total_debited': '5000.00',
        'grand_total_collected_by_payroll': '4500.00',
        // False for an empty list, so the app does not read it.
        'can_update': false,
      });
      expect(list.totals.credited, 15000);
      expect(list.totals.debited, 5000);
      expect(list.totals.collectedByPayroll, 4500);
      expect(list.totals.netBalance, 10000);
      expect(list.totals.outstanding, 500);
    });

    test('the collection utils answer reads the employees', () {
      final utils = MessFoodingCollectionUtilsResponse.fromJson({
        'employees': {
          'count': 1,
          'next': null,
          'results': [
            {
              'employee_id': 'EMP-001',
              'employee_first_name': 'Jane',
              'employee_middle_name': '',
              'employee_last_name': 'Doe',
              'employee_department__name': 'Kitchen',
              'employee_designation__title': 'Cook',
            },
          ],
        },
      });
      expect(utils.employees?.results.single.designationName, 'Cook');
    });

    test('a bulk upload result is read', () {
      final result = MessFoodingBulkUploadResult.fromJson({
        'created': 4,
        'updated': 2,
        'message': '4 records created, 2 records updated successfully',
      });
      expect(result.created, 4);
      expect(result.updated, 2);
    });
  });

  group('bulk upload refusals', () {
    test('rows are pulled out of the stringified dict', () {
      const message =
          "{'row_errors': [{'row': 'Row 6', 'error': 'Date is required'}, "
          "{'row': 'Row 9', 'error': \"Employee 'EMP-9' not found in this "
          "company\"}]}";
      final errors = parseMessFoodingBulkRowErrors(message);
      expect(errors, hasLength(2));
      expect(errors[0].row, 'Row 6');
      expect(errors[0].error, 'Date is required');
      expect(errors[1].row, 'Row 9');
      expect(errors[1].error, "Employee 'EMP-9' not found in this company");
    });

    test('anything else is not row errors', () {
      expect(
        parseMessFoodingBulkRowErrors('No data rows found in the file'),
        isEmpty,
      );
      expect(parseMessFoodingBulkRowErrors(null), isEmpty);
      expect(parseMessFoodingBulkRowErrors(''), isEmpty);
    });
  });
}
