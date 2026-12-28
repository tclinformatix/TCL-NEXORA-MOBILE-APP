import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_common_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_config_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_entry_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_header_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_disbursement_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException messFoodingError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

AuditHistoryByIdResponse<MessFoodingHistoryByIdData> _emptyHistory(
  String model,
  int pk,
) => AuditHistoryByIdResponse.fromJson(
  json: {
    'model_name': model,
    'record_id': '$pk',
    'total_changes': 0,
    'history': <dynamic>[],
  },
  moduleDataParser: MessFoodingHistoryByIdData.fromJson,
);

// ── JSON, in the shapes the serializers send ─────────────────────────────────

Map<String, dynamic> messFoodingConfigJson({
  required int id,
  String company = 'Tanvir Constructions',
  String location = 'Head Office',
}) => {'pk': id, 'company_name': company, 'location_name': location};

Map<String, dynamic> payrollCollectionJson({
  int id = 1,
  String run = 'July 2026 Payroll',
  String amount = '4500.00',
  String debited = '5000.00',
  String shortfall = '500.00',
  int employees = 12,
  String? voucherNo = 'JV-0042',
  String? voucherStatus = 'POSTED',
}) => {
  'collection_id': id,
  'payroll_run_id': 30 + id,
  'payroll_run_name': run,
  'payroll_run_status': 'APPROVED',
  'pay_period': 'July 2026',
  'amount': amount,
  'debited_amount': debited,
  'shortfall': shortfall,
  'employee_count': employees,
  'collected_at': '2026-08-02T10:00:00+06:00',
  'voucher_no': voucherNo,
  'voucher_status': voucherStatus,
  'journal_entry_id': voucherNo == null ? null : 900 + id,
};

/// A row of `list/`: the header plus its annotated totals and what its status
/// still allows (a draft can be submitted, a submitted header finalized).
Map<String, dynamic> messFoodingHeaderJson({
  required int id,
  String location = 'Head Office',
  String period = 'July 2026',
  String status = 'Draft',
  List<Map<String, dynamic>> collections = const [],
  double disbursed = 0,
  double collectable = 0,
  double collected = 0,
}) => {
  'pk': id,
  'mess_fooding_company': 'Tanvir Constructions',
  'mess_fooding_location': location,
  'pay_period_name': period,
  'status': status,
  'payroll_collections': collections,
  'total_disbursed': disbursed.toStringAsFixed(2),
  'total_collectable': collectable.toStringAsFixed(2),
  'total_collected': collected.toStringAsFixed(2),
  'net_balance': (disbursed - collectable).toStringAsFixed(2),
  'can_submit': status == 'Draft',
  'can_finalize': status == 'Submitted',
};

Map<String, dynamic> messFoodingHeaderDetailJson({
  required int id,
  String location = 'Head Office',
  String period = 'July 2026',
  String status = 'Draft',
  String periodStatus = 'OPEN',
  bool canSubmit = true,
  bool canFinalize = false,
  bool canEdit = true,
  bool canDelete = true,
  List<Map<String, dynamic>> collections = const [],
}) => {
  'pk': id,
  'mess_fooding_information': {
    'pk': 5,
    'company_name': 'Tanvir Constructions',
    'location_name': location,
  },
  'pay_period_information': {
    'id': 9,
    'company': 7,
    'company_name': 'Tanvir Constructions',
    'company_short_name': 'TCL',
    'period_name': period,
    'start_date': '2026-07-01',
    'end_date': '2026-07-31',
    'payment_date': '2026-08-05',
    'status': periodStatus,
  },
  'status': status,
  'payroll_collections': collections,
  'can_submit': canSubmit,
  'can_finalize': canFinalize,
  'can_edit': canEdit,
  'can_delete': canDelete,
};

Map<String, dynamic> disbursementJson({
  required int id,
  String date = '2026-07-05',
  String amount = '10000.00',
}) => {
  'pk': id,
  'mess_fooding_company': 'Tanvir Constructions',
  'mess_fooding_location': 'Head Office',
  'pay_period_name': 'July 2026',
  'date': date,
  'amount': amount,
  'header_status': 'Draft',
};

Map<String, dynamic> collectionJson({
  required int id,
  String employee = 'Jane Doe',
  String code = 'EMP-001',
  String date = '2026-07-06',
  String amount = '150.00',
}) => {
  'pk': id,
  'employee_name': employee,
  'employee_id_display': code,
  'pay_period_name': 'July 2026',
  'date': date,
  'amount': amount,
};

// ── Models ───────────────────────────────────────────────────────────────────

MessFoodingConfigModel messFoodingConfig({
  required int id,
  String location = 'Head Office',
}) => MessFoodingConfigModel.fromJson(
  messFoodingConfigJson(id: id, location: location),
);

MessFoodingHeaderModel messFoodingHeader({
  required int id,
  String location = 'Head Office',
  String period = 'July 2026',
  String status = 'Draft',
  List<Map<String, dynamic>> collections = const [],
  double disbursed = 0,
  double collectable = 0,
  double collected = 0,
}) => MessFoodingHeaderModel.fromJson(
  messFoodingHeaderJson(
    id: id,
    location: location,
    period: period,
    status: status,
    collections: collections,
    disbursed: disbursed,
    collectable: collectable,
    collected: collected,
  ),
);

MessFoodingHeaderDetailModel messFoodingHeaderDetail({
  int id = 1,
  String status = 'Draft',
  String periodStatus = 'OPEN',
  bool canSubmit = true,
  bool canFinalize = false,
  bool canEdit = true,
  bool canDelete = true,
  List<Map<String, dynamic>> collections = const [],
}) => MessFoodingHeaderDetailModel.fromJson(
  messFoodingHeaderDetailJson(
    id: id,
    status: status,
    periodStatus: periodStatus,
    canSubmit: canSubmit,
    canFinalize: canFinalize,
    canEdit: canEdit,
    canDelete: canDelete,
    collections: collections,
  ),
);

const List<MessFoodingCompanyModel> defaultMessFoodingCompanies = [
  MessFoodingCompanyModel(
    id: 7,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
  ),
  MessFoodingCompanyModel(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
];

MessFoodingPageInfo _pageInfo(int total, int page, int pageSize) =>
    MessFoodingPageInfo(
      count: total,
      totalPages: total == 0 ? 1 : (total / pageSize).ceil(),
      currentPage: page,
      pageSize: pageSize,
    );

List<T> _slice<T>(List<T> all, int page, int pageSize) {
  final start = (page - 1) * pageSize;
  return start >= all.length ? <T>[] : all.skip(start).take(pageSize).toList();
}

UtilsPaginatedList<T> _utilsPage<T>(List<T> items, {String? next}) =>
    UtilsPaginatedList<T>(count: items.length, next: next, results: items);

// ── Config ───────────────────────────────────────────────────────────────────

const List<MessFoodingLocationOption> defaultMessFoodingLocations = [
  MessFoodingLocationOption(id: 1, name: 'Head Office', locationCode: 'HQ'),
  MessFoodingLocationOption(id: 2, name: 'Annex', locationCode: 'AX'),
];

/// Serves [configs] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeMessFoodingConfigRepository extends Fake
    implements MessFoodingConfigRepository {
  List<MessFoodingConfigModel> configs;
  List<MessFoodingCompanyModel> companies;
  List<MessFoodingLocationOption> locations;

  FakeMessFoodingConfigRepository({
    List<MessFoodingConfigModel>? configs,
    this.companies = defaultMessFoodingCompanies,
    this.locations = defaultMessFoodingLocations,
  }) : configs =
           configs ??
           [
             messFoodingConfig(id: 2, location: 'Annex'),
             messFoodingConfig(id: 1, location: 'Head Office'),
           ];

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> locationQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;

  @override
  Future<MessFoodingConfigUtilsResponse> fetchCompanies() async {
    final error = utilsError;
    if (error != null) throw error;
    return MessFoodingConfigUtilsResponse(companies: companies);
  }

  @override
  Future<MessFoodingConfigUtilsResponse> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    locationQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return MessFoodingConfigUtilsResponse(
      companies: const [],
      locations: _utilsPage(locations),
    );
  }

  @override
  Future<MessFoodingConfigListResponseModel> fetchConfigs({
    required int companyId,
    int? locationId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return MessFoodingConfigListResponseModel(
      page: _pageInfo(configs.length, page ?? 1, pageSize),
      results: _slice(configs, page ?? 1, pageSize),
    );
  }

  @override
  Future<MessFoodingConfigDetailModel> createConfig(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return MessFoodingConfigDetailModel(
      id: 100 + created.length,
      locationName: 'New',
    );
  }

  @override
  Future<void> deleteConfig(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    configs = configs.where((c) => c.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return _emptyHistory('MessFooding', pk);
  }
}

// ── Header ───────────────────────────────────────────────────────────────────

const List<MessFoodingStatusOption> _statuses = defaultMessFoodingStatuses;

final List<MessFoodingPayPeriodModel> defaultMessFoodingPayPeriods = [
  MessFoodingPayPeriodModel(
    id: 9,
    periodName: 'July 2026',
    startDate: DateTime(2026, 7, 1),
    endDate: DateTime(2026, 7, 31),
  ),
  MessFoodingPayPeriodModel(
    id: 8,
    periodName: 'June 2026',
    startDate: DateTime(2026, 6, 1),
    endDate: DateTime(2026, 6, 30),
  ),
];

const List<MessFoodingOption> defaultMessFoodingOptions = [
  MessFoodingOption(
    id: 5,
    companyName: 'Tanvir Constructions',
    locationName: 'Head Office',
  ),
  MessFoodingOption(
    id: 6,
    companyName: 'Tanvir Constructions',
    locationName: 'Annex',
  ),
];

class FakeMessFoodingHeaderRepository extends Fake
    implements MessFoodingHeaderRepository {
  List<MessFoodingHeaderModel> headers;
  List<MessFoodingCompanyModel> companies;
  MessFoodingHeaderDetailModel detail;

  FakeMessFoodingHeaderRepository({
    List<MessFoodingHeaderModel>? headers,
    this.companies = defaultMessFoodingCompanies,
    MessFoodingHeaderDetailModel? detail,
  }) : headers =
           headers ??
           [
             messFoodingHeader(
               id: 2,
               location: 'Annex',
               status: 'Submitted',
               collections: [payrollCollectionJson()],
             ),
             messFoodingHeader(id: 1),
           ],
       detail = detail ?? messFoodingHeaderDetail();

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> optionQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> submitted = [];
  final List<int> finalized = [];
  final List<({int payPeriodId, int headerId})> exports = [];
  final List<int> historyRequests = [];
  final List<({MessFoodingBulkAction action, int companyId, List<int> ids})>
  bulkCalls = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? detailsError;
  ApiException? exportError;

  /// Refuses the whole bulk request, as a 400 on `company_id` / `ids` does.
  ApiException? bulkError;

  /// Headers the backend would report as failed (id -> its message).
  final Map<int, String> bulkRefusals = {};

  @override
  Future<MessFoodingHeaderUtilsResponse> fetchStaticUtils() async {
    return MessFoodingHeaderUtilsResponse(
      companies: companies,
      statuses: _statuses,
    );
  }

  @override
  Future<MessFoodingHeaderUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool messFooding = false,
    bool payPeriods = false,
    String? messFoodingSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    optionQueries.add({
      'company_id': companyId,
      'mess_fooding': messFooding,
      'pay_periods': payPeriods,
      'mess_fooding_search': messFoodingSearch,
      'pay_period_search': payPeriodSearch,
    });
    return MessFoodingHeaderUtilsResponse(
      messFoodings: messFooding ? _utilsPage(defaultMessFoodingOptions) : null,
      payPeriods: payPeriods ? _utilsPage(defaultMessFoodingPayPeriods) : null,
    );
  }

  @override
  Future<MessFoodingHeaderListResponseModel> fetchHeaders({
    required int companyId,
    int? messFoodingId,
    int? payPeriodId,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'mess_fooding_id': messFoodingId,
      'pay_period_id': payPeriodId,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return MessFoodingHeaderListResponseModel(
      page: _pageInfo(headers.length, page ?? 1, pageSize),
      results: _slice(headers, page ?? 1, pageSize),
    );
  }

  @override
  Future<MessFoodingHeaderDetailModel> fetchDetails(int pk) async {
    final error = detailsError;
    if (error != null) throw error;
    return detail;
  }

  @override
  Future<MessFoodingHeaderDetailModel> createHeader(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return messFoodingHeaderDetail(id: 100 + created.length);
  }

  @override
  Future<MessFoodingHeaderDetailModel> updateHeader(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return detail;
  }

  @override
  Future<void> deleteHeader(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    headers = headers.where((h) => h.id != pk).toList();
  }

  /// Moves each named header on and reports it, never all-or-nothing, as the
  /// backend does; [bulkRefusals] are reported as failed and left alone.
  @override
  Future<MessFoodingBulkActionResult> bulkAction({
    required MessFoodingBulkAction action,
    required int companyId,
    required List<int> ids,
  }) async {
    final error = bulkError;
    if (error != null) throw error;
    bulkCalls.add((action: action, companyId: companyId, ids: ids));

    final nextStatus = action == MessFoodingBulkAction.submit
        ? 'Submitted'
        : 'Finalized';
    final items = <MessFoodingBulkActionItem>[];
    for (final id in ids) {
      final header = headers.where((h) => h.id == id).firstOrNull;
      final refusal = bulkRefusals[id];
      if (header == null || refusal != null) {
        items.add(
          MessFoodingBulkActionItem(
            id: id,
            location: header?.locationName ?? '',
            payPeriod: header?.payPeriodName ?? '',
            success: false,
            status: '',
            message:
                refusal ??
                'Not found, or outside the locations you can manage.',
          ),
        );
        continue;
      }
      headers = [
        for (final h in headers)
          if (h.id == id)
            messFoodingHeader(
              id: h.id,
              location: h.locationName,
              period: h.payPeriodName,
              status: nextStatus,
            )
          else
            h,
      ];
      items.add(
        MessFoodingBulkActionItem(
          id: id,
          location: header.locationName,
          payPeriod: header.payPeriodName,
          success: true,
          status: nextStatus,
          message: action == MessFoodingBulkAction.submit
              ? 'Submitted for finalization.'
              : 'Finalized.',
        ),
      );
    }
    final succeeded = items.where((item) => item.success).length;
    return MessFoodingBulkActionResult(
      results: items,
      successCount: succeeded,
      failedCount: items.length - succeeded,
      message: '$succeeded of ${items.length} header(s) ${action.pastTense}.',
    );
  }

  /// A successful submit / finalize moves the record on, as the backend does.
  @override
  Future<MessFoodingHeaderDetailModel> submitHeader(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    submitted.add(pk);
    detail = messFoodingHeaderDetail(
      id: pk,
      status: 'Submitted',
      canSubmit: false,
      canFinalize: true,
      canEdit: false,
      canDelete: false,
    );
    return detail;
  }

  @override
  Future<MessFoodingHeaderDetailModel> finalizeHeader(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    finalized.add(pk);
    detail = messFoodingHeaderDetail(
      id: pk,
      status: 'Finalized',
      canSubmit: false,
      canFinalize: false,
      canEdit: false,
      canDelete: false,
    );
    return detail;
  }

  /// Each summary export asked for.
  final List<({int companyId, int payPeriodId, List<int>? headerIds})>
  summaryExports = [];

  @override
  Future<DownloadResult> exportSummaryPdf({
    required int companyId,
    required int payPeriodId,
    List<int>? headerIds,
  }) async {
    final error = exportError;
    if (error != null) throw error;
    summaryExports.add((
      companyId: companyId,
      payPeriodId: payPeriodId,
      headerIds: headerIds,
    ));
    return const DownloadResult(fileName: 'summary.pdf', savedPath: null);
  }

  @override
  Future<DownloadResult> exportPdf({
    required int payPeriodId,
    required int headerId,
  }) async {
    final error = exportError;
    if (error != null) throw error;
    exports.add((payPeriodId: payPeriodId, headerId: headerId));
    return const DownloadResult(fileName: 'sheet.pdf', savedPath: null);
  }

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return _emptyHistory('MessFoodingHeader', pk);
  }
}

// ── Disbursements ────────────────────────────────────────────────────────────

class FakeMessFoodingDisbursementRepository extends Fake
    implements MessFoodingDisbursementRepository {
  List<MessFoodingDisbursementModel> items;
  double grandTotal;

  FakeMessFoodingDisbursementRepository({
    List<MessFoodingDisbursementModel>? items,
    this.grandTotal = 15000,
  }) : items =
           items ??
           [
             MessFoodingDisbursementModel.fromJson(
               disbursementJson(id: 2, date: '2026-07-10', amount: '5000.00'),
             ),
             MessFoodingDisbursementModel.fromJson(
               disbursementJson(id: 1, date: '2026-07-05'),
             ),
           ];

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];

  ApiException? mutationError;
  ApiException? listError;

  @override
  Future<MessFoodingDisbursementListResponseModel> fetchDisbursements({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'header_id': headerId,
      'start_date': startDate,
      'end_date': endDate,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return MessFoodingDisbursementListResponseModel(
      page: _pageInfo(items.length, page ?? 1, pageSize),
      results: _slice(items, page ?? 1, pageSize),
      grandTotalCredited: grandTotal,
    );
  }

  @override
  Future<MessFoodingDisbursementModel> createDisbursement(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return MessFoodingDisbursementModel.fromJson(
      disbursementJson(id: 100 + created.length),
    );
  }

  @override
  Future<MessFoodingDisbursementModel> updateDisbursement(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return MessFoodingDisbursementModel.fromJson(disbursementJson(id: pk));
  }

  @override
  Future<void> deleteDisbursement(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    items = items.where((d) => d.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async => _emptyHistory('MessFoodingCredited', pk);
}

// ── Collections ──────────────────────────────────────────────────────────────

class FakeMessFoodingCollectionRepository extends Fake
    implements MessFoodingCollectionRepository {
  List<MessFoodingCollectionModel> items;
  MessFoodingTotals totals;

  FakeMessFoodingCollectionRepository({
    List<MessFoodingCollectionModel>? items,
    this.totals = const MessFoodingTotals(
      credited: 15000,
      debited: 5000,
      collectedByPayroll: 4500,
    ),
  }) : items =
           items ??
           [
             MessFoodingCollectionModel.fromJson(collectionJson(id: 2)),
             MessFoodingCollectionModel.fromJson(
               collectionJson(
                 id: 1,
                 employee: 'John Roe',
                 code: 'EMP-002',
                 amount: '200.00',
               ),
             ),
           ];

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> employeeQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];

  ApiException? mutationError;
  ApiException? listError;

  @override
  Future<MessFoodingCollectionUtilsResponse> fetchEmployees({
    required int companyId,
    int? payPeriodId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeQueries.add({
      'company_id': companyId,
      'pay_period_id': payPeriodId,
      'search': search,
      'page_params': pageParams,
    });
    return MessFoodingCollectionUtilsResponse(
      employees: _utilsPage([
        MessFoodingEmployeeOption.fromJson({
          'employee_id': 'EMP-001',
          'employee_first_name': 'Jane',
          'employee_middle_name': '',
          'employee_last_name': 'Doe',
        }),
        MessFoodingEmployeeOption.fromJson({
          'employee_id': 'EMP-002',
          'employee_first_name': 'John',
          'employee_middle_name': '',
          'employee_last_name': 'Roe',
        }),
      ]),
    );
  }

  @override
  Future<MessFoodingCollectionListResponseModel> fetchCollections({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'header_id': headerId,
      'start_date': startDate,
      'end_date': endDate,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return MessFoodingCollectionListResponseModel(
      page: _pageInfo(items.length, page ?? 1, pageSize),
      results: _slice(items, page ?? 1, pageSize),
      totals: totals,
    );
  }

  @override
  Future<void> createCollection(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
  }

  @override
  Future<void> updateCollection(int pk, Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
  }

  @override
  Future<void> deleteCollection(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    items = items.where((c) => c.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async => _emptyHistory('MessFoodingDebited', pk);
}
