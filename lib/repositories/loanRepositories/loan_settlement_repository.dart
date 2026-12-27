import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../models/loan/loan_settlement_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/json_read.dart';
import '../leaveManagementRepositories/leave_multipart_request.dart'
    show toMultipartFile;
import '../salaryAdvanceRepositories/salary_advance_repository_base.dart';

/// Loan settlements: paying a loan back outside payroll.
///
/// The employee's own (`loan/employee/settlements/`, guarded by `my-loans`) and
/// everyone's (`loan-settlements/`, guarded by `loan-repayments`) answer with
/// the same shapes, so `own` only picks the address. Raising and changing one
/// from the app is for the employee; confirming the money is done on the web.
class LoanSettlementRepository extends SalaryAdvanceRepositoryBase {
  LoanSettlementRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// Every settlement of one of the caller's loans, newest first. A loan has
  /// one open at a time, so one page holds them all.
  Future<List<LoanSettlement>> fetchMine(int loanId) async {
    final json = await getJson(
      ApiEndpoints.myLoanSettlementsFetchAll,
      queryParams: {'loan_id': loanId, 'page': 1, 'page_size': 100},
      failureMessage: 'Failed to load the settlements of this loan',
    );
    return [
      for (final item in jsonMaps(json['results']))
        LoanSettlement.fromJson(item),
    ];
  }

  /// What settling [loanId] on [date] (`yyyy-MM-dd`) would cost.
  Future<LoanSettlementQuote> fetchQuote({
    required int loanId,
    required String date,
    required String settlementType,
  }) async {
    return LoanSettlementQuote.fromJson(
      await getJson(
        ApiEndpoints.myLoanSettlementQuote,
        queryParams: {
          'loan_id': loanId,
          'date': date,
          'settlement_type': settlementType,
        },
        failureMessage: 'Failed to work out what is owed',
      ),
    );
  }

  Future<LoanSettlementDetails> fetchDetails(
    int id, {
    required bool own,
  }) async {
    return LoanSettlementDetails.fromJson(
      await getJson(
        own
            ? ApiEndpoints.myLoanSettlementDetails(id.toString())
            : ApiEndpoints.loanSettlementDetails(id.toString()),
        failureMessage: 'Failed to load the settlement',
      ),
    );
  }

  /// Creates a Draft; it reaches the approvers once submitted.
  Future<LoanSettlementDetails> create(Map<String, dynamic> data) async =>
      _read(
        await apiService.post(
          ApiEndpoints.myLoanSettlementCreate,
          data: data,
          requiresAuth: true,
          backend: backend,
        ),
        'Failed to create the settlement',
      );

  Future<LoanSettlementDetails> update(
    int id,
    Map<String, dynamic> data,
  ) async => _read(
    await apiService.patch(
      ApiEndpoints.myLoanSettlementUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    ),
    'Failed to update the settlement',
  );

  Future<void> submit(int id) => _post(
    ApiEndpoints.myLoanSettlementSubmit(id.toString()),
    'Failed to submit the settlement',
  );

  Future<void> cancel(int id, {String reason = ''}) => _post(
    ApiEndpoints.myLoanSettlementCancel(id.toString()),
    'Failed to cancel the settlement',
    data: {'reason': reason},
  );

  Future<void> delete(int id) async {
    decodeOrThrow(
      await apiService.delete(
        ApiEndpoints.myLoanSettlementDelete(id.toString()),
        requiresAuth: true,
        backend: backend,
      ),
      'Failed to delete the settlement',
    );
  }

  // ── Proof of payment ──────────────────────────────────────────────────────

  Future<void> addAttachments(int id, List<PlatformFile> files) async {
    final form = FormData();
    for (final file in files) {
      form.files.add(MapEntry('files', await toMultipartFile(file)));
    }
    decodeOrThrow(
      await apiService.dio.post<dynamic>(
        apiService.absoluteUrl(
          backend: backend,
          endpoint: ApiEndpoints.myLoanSettlementAttachments(id.toString()),
        ),
        data: form,
        options: Options(
          contentType: 'multipart/form-data',
          extra: const {'requiresAuth': true},
        ),
      ),
      'Failed to upload the proof of payment',
    );
  }

  Future<void> deleteAttachment(int id, int attachmentId) async {
    decodeOrThrow(
      await apiService.delete(
        ApiEndpoints.myLoanSettlementAttachment(
          id.toString(),
          attachmentId.toString(),
        ),
        requiresAuth: true,
        backend: backend,
      ),
      'Failed to remove the file',
    );
  }

  /// Opens the file on the device. A browser tab would not carry the sign-in,
  /// so the web build saves it instead.
  Future<void> openAttachment(
    int id,
    LoanSettlementAttachment attachment, {
    required bool own,
  }) async {
    final pk = id.toString();
    final fileId = attachment.id.toString();
    final url = apiService.absoluteUrl(
      backend: backend,
      endpoint: own
          ? ApiEndpoints.myLoanSettlementAttachment(pk, fileId)
          : ApiEndpoints.loanSettlementAttachment(pk, fileId),
    );
    if (kIsWeb) {
      await downloadManager.downloadFileToDownloads(
        url: url,
        fileName: attachment.fileName,
      );
      return;
    }
    await downloadManager.openRemoteFile(
      url: url,
      fileName: '${attachment.id}_${attachment.fileName}',
    );
  }

  LoanSettlementDetails _read(Response<dynamic> response, String failure) =>
      LoanSettlementDetails.fromJson(decodeOrThrow(response, failure));

  Future<void> _post(
    String endpoint,
    String failure, {
    Map<String, dynamic>? data,
  }) async {
    decodeOrThrow(
      await apiService.post(
        endpoint,
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
      failure,
    );
  }
}
