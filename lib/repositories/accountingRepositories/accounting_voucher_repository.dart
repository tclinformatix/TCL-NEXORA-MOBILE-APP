import 'dart:developer';

import 'package:nexora/models/accounting_voucher_management_models.dart';
import 'package:nexora/models/audit_history_models.dart';

import '../../models/accounting_voucher_type_models.dart';
import '../../models/voucher_history_by_id_response.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

enum AccountingVoucherTypeStatus { initial, loading, loaded, empty, error }

class AccountingVoucherRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AccountingVoucherRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp
  }) : _apiService = apiService;

  Future<AccountingVoucherUtilsModel?> fetchUtils({String? companyUuid}) async {
    final response = await _apiService.get(
        // "${ApiEndpoints.accountingJournalEntriesUtils}${companyUuid != null ? '?company_id=$companyUuid': ''}",
        ApiEndpoints.accountingJournalEntriesUtils,
        queryParams: {"company_id": companyUuid},
        requiresAuth: true,
        backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingVoucherUtilsModel.fromJson(decoded);
    }

    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> reverseVoucherEntry({required String voucherUuid, required String reason}) async {
    final response = await _apiService.post(
      ApiEndpoints.accountingJournalEntriesReverse(voucherUuid),
      <String, dynamic>{
        'reason': reason,
        'reversal_date': DateTime.now().toIso8601String().split('T').first,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? decoded['message']?.toString();
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to reverse voucher entry',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> submitVoucherEntry({required String voucherUuid}) async {
    final response = await _apiService.post(
      ApiEndpoints.accountingJournalEntriesSubmit(voucherUuid),
      const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? decoded['messsage']?.toString();
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to submit voucher entry',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> resubmitVoucherEntry({required String voucherUuid}) async {
    final response = await _apiService.post(
      ApiEndpoints.accountingJournalEntriesResubmit(voucherUuid),
      const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? decoded['message']?.toString();
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to resubmit voucher entry',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<bool> canResubmitVoucherEntry({required String voucherUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalEntriesCanResubmit(voucherUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['can_resubmit'] == true;
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to check can resubmit',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherLineModel> createVoucherLine({
    required String voucherUuid,
    required int accountId,
    required String costCenterId,
    required double debit,
    required double credit,
    String? description,
  }) async {
    final payload = <String, dynamic>{
      'entry_id': voucherUuid,
      'account_id': accountId.toString(),
      'cost_center_id': costCenterId,
      'debit': debit,
      'credit': credit,
      if (description != null) 'description': description,
    };
    payload.removeWhere((key, value) => value == null);

    final response = await _apiService.post(
      ApiEndpoints.accountingJournalEntryLinesCreate,
      payload,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherLineModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create voucher line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherLineModel> updateVoucherLine({
    required String voucherLineUuid,
    int? accountId,
    String? costCenterId,
    double? debit,
    double? credit,
    String? description,
  }) async {
    final payload = <String, dynamic>{
      if (accountId != null) 'account_id': accountId.toString(),
      if (costCenterId != null) 'cost_center_id': costCenterId,
      if (debit != null) 'debit': debit,
      if (credit != null) 'credit': credit,
      if (description != null) 'description': description,
    };
    payload.removeWhere((key, value) => value == null);

    final response = await _apiService.post(
      ApiEndpoints.accountingJournalEntryLinesUpdate(voucherLineUuid),
      payload,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherLineModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update voucher line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteVoucherLine({required String voucherLineUuid}) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingJournalEntryLinesDelete(voucherLineUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete voucher line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherLinesUtilsModel> fetchVoucherLinesUtils({required String companyUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalEntriesVoucherLinesUtils,
      queryParams: {"company_id": companyUuid},
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherLinesUtilsModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherModelBasic> createVoucherEntry({
    required Map<String, dynamic> data,
  }) async {
    data.removeWhere((key, value) => value == null);
    final response = await _apiService.post(
      ApiEndpoints.accountingJournalEntriesCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherModelBasic.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create voucher entry',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherModelBasic> updateVoucherEntry({
    required String voucherUuid,
    required Map<String, dynamic> data,
  }) async {
    data.removeWhere((key, value) => value == null);

    final response = await _apiService.patch(
      ApiEndpoints.accountingJournalEntriesUpdate(voucherUuid),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherModelBasic.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update voucher entry',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  String buildVoucherExportPdfUrl({required String voucherUuid}) {
    return _apiService.absoluteUrl(
      backend: backend,
      endpoint: ApiEndpoints.accountingJournalEntriesExport(voucherUuid),
    );
  }

  Future<List<VoucherTypeModel>> fetchVoucherTypes({String? companyUuid}) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingJournalTypeFetch}${companyUuid != null ? '?company_id=$companyUuid': ''}",
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return (decoded as List).map((e) => VoucherTypeModel.fromJson(e)).toList(growable: false);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher types',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherTypeModel?> createVoucherType({
    required Map<String, dynamic> data
  }) async {
    data.removeWhere((key, value) => value == null);
    final response = await _apiService.post(
      ApiEndpoints.accountingJournalTypeCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherTypeModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create voucher type',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherTypeModel?> updateVoucherType({
    required String voucherUuid,
    required Map<String, dynamic> data
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.accountingJournalTypeUpdate(voucherUuid),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherTypeModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update voucher type',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteVoucherType({required String voucherUuid}) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingJournalTypeDelete(voucherUuid),
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete voucher type',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchVoucherTypesModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalTypeHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher types history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<VoucherTypeHistoryByIdResponse>> fetchVoucherTypeHistoryById({required String voucherUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalTypeHistoryById(voucherUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: VoucherTypeHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher type history by id',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherEntriesResponse> fetchVoucherEntries({
    required String companyUuid,
    String? voucherTypeUuid,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? voucherEntryStatus,
    String? search,
    int? page,
  }) async {
    final queryParams = {
      'company_id': companyUuid,
      if (voucherTypeUuid != null) 'journal_id': voucherTypeUuid,
      if (dateFrom != null) 'start_date': dateFrom.toIso8601String().split('T').first,
      if (dateTo != null) 'end_date': dateTo.toIso8601String().split('T').first,
      if (voucherEntryStatus != null) 'status': voucherEntryStatus.toUpperCase(),
      if (search != null) 'search': search,
      if (page != null) 'page': page,
    };

    final response = await _apiService.get(
      ApiEndpoints.accountingJournalEntriesFetch,
      requiresAuth: true,
      backend: backend,
      queryParams: queryParams,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherEntriesResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher entries',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<VoucherDetailModel> fetchVoucherEntryById({required String voucherUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalEntriesFetchById(voucherUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return VoucherDetailModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher entry by id',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> archiveVoucherEntry({required String voucherUuid}) async {
    final response = await _apiService.patch(
      ApiEndpoints.accountingJournalEntriesArchive(voucherUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to archive voucher entry',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchVouchersModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalEntriesHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! <300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<VoucherHistoryByIdResponse>> fetchVoucherHistoryById({required String voucherUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalEntriesHistoryById(voucherUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: VoucherHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch voucher type history by id',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

}