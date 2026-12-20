import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/loan/loan_type_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/repositories/loanRepositories/loan_type_repository.dart';
import 'package:nexora/utils/api_exception.dart';

// Canned Loan Type responses and the fake repository that serves them. The
// shapes are what `LoanTypeListSerializer` / `LoanTypeDetailSerializer` send:
// money and percentages as strings, the field a limit type doesn't use as null.

ApiException loanTypeError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const _companyJson = [
  {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 8, 'name': 'Tanvir Textiles', 'short_name': 'TTL'},
];

const _repaymentLabels = {
  'MONTHLY': 'Monthly Installments',
  'QUARTERLY': 'Quarterly Installments',
  'LUMP_SUM': 'Lump Sum',
  'DEDUCTION': 'Salary Deduction',
};

const _limitLabels = {
  'FIXED': 'Fixed Amount',
  'PERCENTAGE': 'Percentage of Salary',
};

const _methodLabels = {
  'FLAT': 'Flat Rate',
  'REDUCING_BALANCE': 'Reducing Balance',
};

/// `utils/?static=true`.
LoanTypeUtilsResponse loanTypeUtils() => LoanTypeUtilsResponse.fromJson({
  'companies': _companyJson,
  'repayment_types': _repaymentLabels,
  'max_loan_calculation_types': _limitLabels,
  'interest_methods': _methodLabels,
});

/// One loan type in the shape `fetch-all/` sends it.
Map<String, dynamic> loanTypeJson({
  required int id,
  String name = 'Car Loan',
  String code = 'LOAN-CAR',
  String limitType = 'FIXED',
  String? amount = '100000.00',
  String? percentage,
  String rate = '5.00',
  String method = 'FLAT',
  int months = 24,
  String repayment = 'MONTHLY',
  bool allowMultiple = false,
  bool isActive = true,
}) => {
  'id': id,
  'loan_name': name,
  'loan_code': code,
  'max_loan_calculation_type': limitType,
  'max_loan_calculation_type_display': _limitLabels[limitType],
  'max_loan_amount': amount,
  'max_loan_percentage': percentage,
  'interest_rate': rate,
  'interest_method': method,
  'interest_method_display': _methodLabels[method],
  'max_repayment_period_months': months,
  'repayment_type': repayment,
  'repayment_type_display': _repaymentLabels[repayment],
  'allow_multiple': allowMultiple,
  'is_active': isActive,
};

/// `{pk}/details/`: the row plus company, description and audit dates.
Map<String, dynamic> loanTypeDetailJson({
  required int id,
  String name = 'Car Loan',
  String code = 'LOAN-CAR',
  String limitType = 'FIXED',
  String? amount = '100000.00',
  String? percentage,
  String rate = '5.00',
  String method = 'FLAT',
  int months = 24,
  String repayment = 'MONTHLY',
  bool allowMultiple = false,
  bool isActive = true,
  String description = 'Vehicle purchase loan.',
}) => {
  ...loanTypeJson(
    id: id,
    name: name,
    code: code,
    limitType: limitType,
    amount: amount,
    percentage: percentage,
    rate: rate,
    method: method,
    months: months,
    repayment: repayment,
    allowMultiple: allowMultiple,
    isActive: isActive,
  ),
  'company_details': _companyJson.first,
  'description': description,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

LoanTypeModel loanType({
  required int id,
  String name = 'Car Loan',
  String code = 'LOAN-CAR',
  String limitType = 'FIXED',
  String? amount = '100000.00',
  String? percentage,
  String rate = '5.00',
  String method = 'FLAT',
  int months = 24,
  String repayment = 'MONTHLY',
  bool allowMultiple = false,
  bool isActive = true,
}) => LoanTypeModel.fromJson(
  loanTypeJson(
    id: id,
    name: name,
    code: code,
    limitType: limitType,
    amount: amount,
    percentage: percentage,
    rate: rate,
    method: method,
    months: months,
    repayment: repayment,
    allowMultiple: allowMultiple,
    isActive: isActive,
  ),
);

/// Three types: a fixed one, a percentage one that allows several loans at
/// once, and an inactive lump-sum one.
List<LoanTypeModel> defaultLoanTypes() => [
  loanType(id: 3),
  loanType(
    id: 2,
    name: 'Salary Loan',
    code: 'LOAN-SAL',
    limitType: 'PERCENTAGE',
    amount: null,
    percentage: '200.00',
    rate: '0.00',
    method: 'REDUCING_BALANCE',
    months: 6,
    repayment: 'DEDUCTION',
    allowMultiple: true,
  ),
  loanType(
    id: 1,
    name: 'Old Loan',
    code: 'LOAN-OLD',
    amount: '20000.00',
    months: 1,
    repayment: 'LUMP_SUM',
    isActive: false,
  ),
];

AuditHistoryByIdResponse<SalaryTypeHistoryByIdData> _emptyHistory(int pk) =>
    AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'LoanType',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );

class FakeLoanTypeRepository extends Fake implements LoanTypeRepository {
  List<LoanTypeModel> types;
  LoanTypeUtilsResponse utils;

  FakeLoanTypeRepository({List<LoanTypeModel>? types})
    : types = types ?? defaultLoanTypes(),
      utils = loanTypeUtils();

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];
  int utilsRequests = 0;

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  LoanTypeDetailModel? detail;

  LoanTypesListResponseModel page(int page, int pageSize) {
    final totalPages = types.isEmpty ? 1 : (types.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= types.length
        ? <LoanTypeModel>[]
        : types.skip(start).take(pageSize).toList();
    return LoanTypesListResponseModel(
      count: types.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<LoanTypeUtilsResponse> fetchUtils() async {
    utilsRequests++;
    final error = utilsError;
    if (error != null) throw error;
    return utils;
  }

  @override
  Future<LoanTypesListResponseModel> fetchLoanTypes({
    required int companyId,
    String? repaymentType,
    String? limitType,
    String? interestMethod,
    bool? allowMultiple,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'repayment_type': repaymentType,
      'limit_type': limitType,
      'interest_method': interestMethod,
      'allow_multiple': allowMultiple,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<LoanTypeDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ?? LoanTypeDetailModel.fromJson(loanTypeDetailJson(id: pk));
  }

  @override
  Future<LoanTypeDetailModel> createLoanType(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return LoanTypeDetailModel.fromJson(
      loanTypeDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<LoanTypeDetailModel> updateLoanType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return LoanTypeDetailModel.fromJson(loanTypeDetailJson(id: pk));
  }

  @override
  Future<void> deleteLoanType(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    types = types.where((t) => t.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return _emptyHistory(pk);
  }
}
