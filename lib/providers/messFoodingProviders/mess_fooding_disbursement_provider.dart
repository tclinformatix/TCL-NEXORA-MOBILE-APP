import 'package:dio/dio.dart' show CancelToken;

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_disbursement_repository.dart';
import '../../utils/permission_registry.dart';
import '../common/paged_list.dart';
import 'mess_fooding_entry_provider_base.dart';

/// The Disbursements tab of a header: the money advanced to the mess, by date.
class MessFoodingDisbursementProvider
    extends MessFoodingEntryProviderBase<MessFoodingDisbursementModel> {
  final MessFoodingDisbursementRepository _repository;

  /// Total of every disbursement of the header, from the last list answer.
  double _grandTotal = 0;

  MessFoodingDisbursementProvider({
    required MessFoodingDisbursementRepository repository,
  }) : _repository = repository;

  @override
  String get feature => PermissionFeature.messFoodingDisbursement;

  @override
  String get entryName => 'disbursement';

  double get grandTotal => _grandTotal;

  @override
  Future<PageResult<MessFoodingDisbursementModel>> requestPage({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancelToken,
  }) async {
    final response = await _repository.fetchDisbursements(
      companyId: companyId,
      headerId: headerId,
      startDate: startDate,
      endDate: endDate,
      search: search,
      page: page,
      pageSize: pageSize,
      cancelToken: cancelToken,
    );
    if (!cancelToken.isCancelled) _grandTotal = response.grandTotalCredited;
    return (
      items: response.results,
      count: response.page.count,
      totalPages: response.page.totalPages,
    );
  }

  @override
  int idOf(MessFoodingDisbursementModel item) => item.id;

  @override
  Future<void> requestCreate(Map<String, dynamic> data) =>
      _repository.createDisbursement(data);

  @override
  Future<void> requestUpdate(int id, Map<String, dynamic> data) =>
      _repository.updateDisbursement(id, data);

  @override
  Future<void> requestDelete(int id) => _repository.deleteDisbursement(id);

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

  @override
  void resetState() {
    _grandTotal = 0;
    super.resetState();
  }
}
