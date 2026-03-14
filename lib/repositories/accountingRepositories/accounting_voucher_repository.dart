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
        "${ApiEndpoints.accountingJournalEntriesUtils}${companyUuid != null ? '?company_id=$companyUuid': ''}",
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

  Future<List<VoucherTypeModel>> fetchVoucherTypes({String? companyUuid}) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingJournalFetch}${companyUuid != null ? '?company_id=$companyUuid': ''}",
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
      ApiEndpoints.accountingJournalCreate,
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
      ApiEndpoints.accountingJournalUpdate(voucherUuid),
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
      ApiEndpoints.accountingJournalDelete(voucherUuid),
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
      ApiEndpoints.accountingJournalHistory,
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

  Future<AuditHistoryByIdResponse<VoucherHistoryByIdResponse>> fetchVoucherTypeHistoryById({required String voucherUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalHistoryById(voucherUuid),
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