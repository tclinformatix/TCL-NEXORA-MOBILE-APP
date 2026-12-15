import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/payroll/manual_tax_models.dart';
import 'package:nexora/models/payroll/tax_bracket_models.dart';
import 'package:nexora/models/payroll/tax_common_models.dart';
import 'package:nexora/models/payroll/tax_summary_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/payrollRepositories/manual_tax_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_bracket_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_summary_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<TaxCompanyModel> taxCompanies = [
  TaxCompanyModel(id: 7, name: 'Tanvir Constructions', shortName: 'TCL'),
  TaxCompanyModel(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
];

AuditHistoryByIdResponse<TaxHistoryByIdData> emptyTaxHistory(int pk) =>
    AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'TaxBracket',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: TaxHistoryByIdData.fromJson,
    );

// ── Tax Brackets ─────────────────────────────────────────────────────────────

/// One bracket, in the shape `fetch-all/` sends it (money as strings).
Map<String, dynamic> taxBracketJson({
  required int id,
  String name = 'First 350k',
  String gender = 'male',
  String min = '0.00',
  String? max = '350000.00',
  String rate = '0.00',
  String from = '2026-07-01',
  String? to,
  bool isActive = true,
  int companyId = 7,
  String companyName = 'Tanvir Constructions',
}) => {
  'id': id,
  'company': companyId,
  'company_name': companyName,
  'gender': gender,
  'bracket_name': name,
  'min_amount': min,
  'max_amount': max,
  'tax_rate': rate,
  'effective_from': from,
  'effective_to': to,
  'is_active': isActive,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

TaxBracketModel taxBracket({
  required int id,
  String name = 'First 350k',
  String gender = 'male',
  String min = '0.00',
  String? max = '350000.00',
  String rate = '0.00',
  bool isActive = true,
  String? to,
}) => TaxBracketModel.fromJson(
  taxBracketJson(
    id: id,
    name: name,
    gender: gender,
    min: min,
    max: max,
    rate: rate,
    isActive: isActive,
    to: to,
  ),
);

/// Three brackets: a free one, a 5% one and an open-ended inactive one.
List<TaxBracketModel> defaultBrackets() => [
  taxBracket(
    id: 3,
    name: 'Rest of income',
    min: '700000.00',
    max: null,
    rate: '15.00',
    isActive: false,
  ),
  taxBracket(
    id: 2,
    name: 'Next 350k',
    min: '350000.01',
    max: '700000.00',
    rate: '5.00',
    to: '2027-06-30',
  ),
  taxBracket(id: 1),
];

class FakeTaxBracketRepository extends Fake implements TaxBracketRepository {
  List<TaxBracketModel> brackets;
  List<TaxCompanyModel> companies;

  FakeTaxBracketRepository({
    List<TaxBracketModel>? brackets,
    this.companies = taxCompanies,
  }) : brackets = brackets ?? defaultBrackets();

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;

  /// When true, a list call waits for the test to complete it (see [pending]),
  /// so answers can be delivered out of order.
  bool deferList = false;
  final List<Completer<TaxBracketListResponse>> pending = [];

  TaxBracketListResponse page(int page, int pageSize) {
    final totalPages = brackets.isEmpty
        ? 1
        : (brackets.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    return TaxBracketListResponse(
      count: brackets.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: start >= brackets.length
          ? <TaxBracketModel>[]
          : brackets.skip(start).take(pageSize).toList(),
    );
  }

  @override
  Future<TaxCompaniesUtils> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return TaxCompaniesUtils(companies: companies);
  }

  @override
  Future<TaxBracketListResponse> fetchBrackets({
    required int companyId,
    String? gender,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'gender': gender,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    if (deferList) {
      final completer = Completer<TaxBracketListResponse>();
      pending.add(completer);
      return completer.future;
    }
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<TaxBracketModel> createBracket(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return taxBracket(id: 100 + created.length);
  }

  @override
  Future<TaxBracketModel> updateBracket(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return taxBracket(id: pk);
  }

  @override
  Future<void> deleteBracket(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    brackets = brackets.where((b) => b.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<TaxHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return emptyTaxHistory(pk);
  }
}

// ── Manual Tax ───────────────────────────────────────────────────────────────

Map<String, dynamic> manualTaxJson({
  required int id,
  String employee = 'EMP-001',
  String name = 'Aminul Islam',
  String amount = '12000.00',
  int companyId = 7,
  String companyName = 'Tanvir Constructions',
}) => {
  'id': id,
  'company': companyId,
  'company_name': companyName,
  'employee': employee,
  'employee_name': name,
  'amount': amount,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

ManualTaxModel manualTax({
  required int id,
  String employee = 'EMP-001',
  String name = 'Aminul Islam',
  String amount = '12000.00',
}) => ManualTaxModel.fromJson(
  manualTaxJson(id: id, employee: employee, name: name, amount: amount),
);

List<ManualTaxModel> defaultManualTaxes() => [
  manualTax(id: 2, employee: 'EMP-002', name: 'Rina Akter', amount: '8500.50'),
  manualTax(id: 1),
];

UtilsPaginatedList<T> optionPage<T>(List<T> items, {String? next}) =>
    UtilsPaginatedList<T>(count: items.length, next: next, results: items);

const defaultLocations = [
  TaxScopeOption(id: 1, label: 'LOC-1 - Dhaka'),
  TaxScopeOption(id: 2, label: 'LOC-2 - Chattogram'),
];
const defaultDepartments = [
  TaxScopeOption(id: 10, label: 'Accounts — Dhaka'),
  TaxScopeOption(id: 11, label: 'Store — Dhaka'),
];
const defaultDesignations = [
  TaxScopeOption(id: 20, label: 'DES-1 - Engineer'),
  TaxScopeOption(id: 21, label: 'DES-2 - Manager'),
];
const defaultEmployees = [
  ManualTaxEmployeeOption(employeeId: 'EMP-001', name: 'Aminul Islam'),
  ManualTaxEmployeeOption(employeeId: 'EMP-002', name: 'Rina Akter'),
  ManualTaxEmployeeOption(employeeId: 'EMP-003', name: 'Sabbir Hossain'),
];

/// A call to `fetchOptions`, as the provider made it.
typedef OptionsQuery = ({
  int companyId,
  Set<ManualTaxOptionKind> kinds,
  int? locationId,
  int? departmentId,
  String? search,
  Map<String, dynamic>? pageParams,
});

class FakeManualTaxRepository extends Fake implements ManualTaxRepository {
  List<ManualTaxModel> records;
  List<TaxCompanyModel> companies;

  FakeManualTaxRepository({
    List<ManualTaxModel>? records,
    this.companies = taxCompanies,
  }) : records = records ?? defaultManualTaxes();

  final List<Map<String, dynamic>> listQueries = [];
  final List<OptionsQuery> optionQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;

  /// Served for the next options call(s); a test replaces what it needs.
  UtilsPaginatedList<TaxScopeOption>? locations = optionPage(defaultLocations);
  UtilsPaginatedList<TaxScopeOption>? departments = optionPage(
    defaultDepartments,
  );
  UtilsPaginatedList<TaxScopeOption>? designations = optionPage(
    defaultDesignations,
  );
  UtilsPaginatedList<ManualTaxEmployeeOption>? employees = optionPage(
    defaultEmployees,
  );

  ManualTaxListResponse page(int page, int pageSize) {
    final totalPages = records.isEmpty ? 1 : (records.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    return ManualTaxListResponse(
      count: records.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: start >= records.length
          ? <ManualTaxModel>[]
          : records.skip(start).take(pageSize).toList(),
    );
  }

  @override
  Future<TaxCompaniesUtils> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return TaxCompaniesUtils(companies: companies);
  }

  @override
  Future<ManualTaxOptionsResponse> fetchOptions({
    required int companyId,
    required Set<ManualTaxOptionKind> kinds,
    int? locationId,
    int? departmentId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    optionQueries.add((
      companyId: companyId,
      kinds: kinds,
      locationId: locationId,
      departmentId: departmentId,
      search: search,
      pageParams: pageParams,
    ));
    return ManualTaxOptionsResponse(
      locations: kinds.contains(ManualTaxOptionKind.location)
          ? locations
          : null,
      departments: kinds.contains(ManualTaxOptionKind.department)
          ? departments
          : null,
      designations: kinds.contains(ManualTaxOptionKind.designation)
          ? designations
          : null,
      employees: kinds.contains(ManualTaxOptionKind.employee)
          ? employees
          : null,
    );
  }

  @override
  Future<ManualTaxListResponse> fetchManualTaxes({
    required int companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? employeeId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'department_id': departmentId,
      'designation_id': designationId,
      'employee_id': employeeId,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<void> createManualTax(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
  }

  @override
  Future<void> updateManualTax(int pk, Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
  }

  @override
  Future<void> deleteManualTax(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    records = records.where((r) => r.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<TaxHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return emptyTaxHistory(pk);
  }
}

// ── Tax Summary ──────────────────────────────────────────────────────────────

Map<String, dynamic> taxRunJson({
  required int id,
  String name = 'October 2026 Payroll',
  String period = 'October 2026',
  String status = 'APPROVED',
  int employees = 12,
  String net = '540000.00',
}) => {
  'id': id,
  'company_name': 'Tanvir Constructions',
  'location_names': 'Dhaka',
  'location_count': 1,
  'fiscal_start_year': '2026-07-01',
  'fiscal_end_year': '2027-06-30',
  'pay_period_name': period,
  'run_name': name,
  'status': status,
  'status_display': status == 'APPROVED' ? 'Approved' : 'Draft',
  'total_employees': employees,
  'total_net_pay': net,
  'can_delete': false,
  'created_at': '2026-10-28T10:00:00+06:00',
  'disbursement': null,
};

TaxPayrollRunModel taxRun({
  required int id,
  String name = 'October 2026 Payroll',
  String period = 'October 2026',
  String status = 'APPROVED',
}) => TaxPayrollRunModel.fromJson(
  taxRunJson(id: id, name: name, period: period, status: status),
);

List<TaxPayrollRunModel> defaultRuns() => [
  taxRun(id: 2, name: 'October 2026 Payroll'),
  taxRun(
    id: 1,
    name: 'September 2026 Payroll',
    period: 'September 2026',
    status: 'DRAFT',
  ),
];

Map<String, dynamic> runSummaryJson() => {
  'payroll_run': {
    'id': 2,
    'run_name': 'October 2026 Payroll',
    'company': 'Tanvir Constructions',
    'pay_period': 'October 2026',
    'fiscal_start_year': '2026-07-01',
    'fiscal_end_year': '2027-06-30',
  },
  'total_net_salary': '540000.00',
  'total_tax_deducted': '23500.50',
  'employees_count': 12,
};

Map<String, dynamic> employeesWithTaxJson() => {
  'payroll_run': {
    'id': 2,
    'run_name': 'October 2026 Payroll',
    'pay_period': 'October 2026',
  },
  'total_employees_with_tax': 2,
  'total_tax_deducted': '3500.00',
  'employees': [
    {
      'employee_id': 'EMP-001',
      'employee_name': 'Aminul Islam',
      'net_salary': '60000.00',
      'total_tax_deducted': '2000.00',
      'tax_breakdown': {'Progressive Tax': '2000.00'},
    },
    {
      'employee_id': 'EMP-002',
      'employee_name': 'Rina Akter',
      'net_salary': '45000.00',
      'total_tax_deducted': '1500.00',
      'tax_breakdown': {'Progressive Tax': '1000.00', 'Manual Tax': '500.00'},
    },
  ],
};

/// The Python `repr` the backend stores inside the PROGRESSIVE TAX line.
const String progressiveDescription =
    'Calculated Total Tax\n'
    "Total breakdown : [{'bracket_name': 'First 350k', 'min_amount': Decimal('0.00'), "
    "'max_amount': Decimal('350000.00'), 'tax_rate': Decimal('0.00'), "
    "'taxable_amount': Decimal('350000.00'), 'tax_amount': Decimal('0.00')}, "
    "{'bracket_name': 'Rest of income', 'min_amount': Decimal('350000.01'), "
    "'max_amount': None, 'tax_rate': Decimal('5.00'), "
    "'taxable_amount': Decimal('40000.00'), 'tax_amount': Decimal('2000.00')}]";

Map<String, dynamic> employeeDetailsJson() => {
  'payroll_run': {
    'id': 2,
    'run_name': 'October 2026 Payroll',
    'pay_period': 'October 2026',
  },
  'employee': {'employee_id': 'EMP-001', 'name': 'Aminul Islam'},
  'net_salary': '60000.00',
  'tax_summary': {
    'total_tax_deducted': '2000.00',
    'tax_breakdown': {'Progressive Tax': '2000.00'},
  },
  'detailed_tax_information': [
    {
      'line_item_type': 'EXEMPTION AMOUNT',
      'description': 'Exemption amount calculated',
      'amount': '120000.00',
      'explanation': 'For Tax Calculation',
      'created_at': '2026-10-28T10:00:00+06:00',
    },
    {
      'line_item_type': 'PROGRESSIVE TAX',
      'description': progressiveDescription,
      'amount': '2000.00',
      'explanation': 'For Tax Calculation',
      'formula': '(5% × 40,000.00) = 2,000.00',
      'created_at': '2026-10-28T10:00:00+06:00',
    },
  ],
};

Map<String, dynamic> fiscalSummaryJson({int runs = 3}) => {
  'fiscal_year': {'start_date': '2026-07-01', 'end_date': '2027-06-30'},
  'total_net_salary': '1620000.00',
  'total_tax_deducted': '70500.00',
  'payroll_runs_count': runs,
  // The backend returns at most the first run here.
  'payroll_runs': [
    {
      'id': 1,
      'run_name': 'July 2026 Payroll',
      'pay_period': 'July 2026',
      'total_net_salary': '540000.00',
      'total_tax_deducted': '23500.00',
      'employees_count': 12,
    },
  ],
};

/// What the provider asked an export for.
typedef ExportCall = ({String url, String name, TaxExportFormat format});

class FakeTaxSummaryRepository extends Fake implements TaxSummaryRepository {
  List<TaxPayrollRunModel> runs;
  List<TaxCompanyModel> companies;

  FakeTaxSummaryRepository({
    List<TaxPayrollRunModel>? runs,
    this.companies = taxCompanies,
  }) : runs = runs ?? defaultRuns();

  final List<Map<String, dynamic>> listQueries = [];
  final List<({int companyId, String? search})> locationQueries = [];
  final List<int> runSummaryRequests = [];
  final List<int> employeeRequests = [];
  final List<({int runId, String employeeId})> detailsRequests = [];
  final List<({String start, String end})> fiscalRequests = [];
  final List<ExportCall> downloads = [];

  ApiException? listError;
  ApiException? utilsError;
  ApiException? summaryError;
  ApiException? downloadError;

  UtilsPaginatedList<TaxScopeOption> locations = optionPage(defaultLocations);
  TaxFiscalYearSummary? fiscalSummary;

  /// When set, the run summary waits for the test to complete it.
  Completer<TaxPayrollRunSummary>? summaryGate;

  TaxSummaryListResponse page(int page, int pageSize) {
    final totalPages = runs.isEmpty ? 1 : (runs.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    return TaxSummaryListResponse(
      count: runs.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: start >= runs.length
          ? <TaxPayrollRunModel>[]
          : runs.skip(start).take(pageSize).toList(),
    );
  }

  @override
  Future<TaxCompaniesUtils> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return TaxCompaniesUtils(companies: companies);
  }

  @override
  Future<UtilsPaginatedList<TaxScopeOption>> fetchLocationOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    locationQueries.add((companyId: companyId, search: search));
    return locations;
  }

  @override
  Future<TaxSummaryListResponse> fetchPayrollRuns({
    required int companyId,
    int? locationId,
    String? fiscalStart,
    String? fiscalEnd,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'fiscal_start': fiscalStart,
      'fiscal_end': fiscalEnd,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<TaxFiscalYearSummary> fetchFiscalYearSummary({
    required int companyId,
    required String fiscalStart,
    required String fiscalEnd,
  }) async {
    fiscalRequests.add((start: fiscalStart, end: fiscalEnd));
    return fiscalSummary ?? TaxFiscalYearSummary.fromJson(fiscalSummaryJson());
  }

  @override
  Future<TaxPayrollRunSummary> fetchPayrollRunSummary(int runId) {
    runSummaryRequests.add(runId);
    final error = summaryError;
    if (error != null) return Future.error(error);
    final gate = summaryGate;
    if (gate != null) return gate.future;
    return Future.value(TaxPayrollRunSummary.fromJson(runSummaryJson()));
  }

  @override
  Future<TaxEmployeesWithTax> fetchEmployeesWithTax(int runId) async {
    employeeRequests.add(runId);
    return TaxEmployeesWithTax.fromJson(employeesWithTaxJson());
  }

  @override
  Future<TaxEmployeeDetails> fetchEmployeeTaxDetails({
    required int runId,
    required String employeeId,
  }) async {
    detailsRequests.add((runId: runId, employeeId: employeeId));
    return TaxEmployeeDetails.fromJson(employeeDetailsJson());
  }

  @override
  String buildFiscalYearExportUrl({
    required int companyId,
    required String fiscalStart,
    required String fiscalEnd,
    required TaxExportFormat format,
  }) =>
      'fiscal?company_id=$companyId&from=$fiscalStart&to=$fiscalEnd&f=${format.param}';

  @override
  String buildPayrollRunExportUrl({
    required int companyId,
    required int runId,
    required TaxExportFormat format,
    bool includeEmployees = false,
  }) =>
      'run/$runId?company_id=$companyId&f=${format.param}&employees=$includeEmployees';

  @override
  String buildEmployeeExportUrl({
    required int companyId,
    required int runId,
    required String employeeId,
    required TaxExportFormat format,
  }) =>
      'employee/$employeeId?company_id=$companyId&run=$runId&f=${format.param}';

  @override
  Future<DownloadResult> download({
    required String url,
    required String name,
    required TaxExportFormat format,
  }) async {
    final error = downloadError;
    if (error != null) throw error;
    downloads.add((url: url, name: name, format: format));
    return DownloadResult(
      fileName: '$name.${format.extension}',
      savedPath: null,
    );
  }
}
