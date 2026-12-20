import 'package:dio/dio.dart' show CancelToken;

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_bulk_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import '../../utils/permission_registry.dart';
import '../common/paged_list.dart';
import 'mess_fooding_entry_provider_base.dart';

/// The Collections tab of a header: what each employee owes the mess for a day,
/// withheld from their salary by payroll. Adds what the bulk upload needs from
/// the provider — the permissions that decide which file formats are offered —
/// to what the disbursements tab does. The upload itself is the shared job-based
/// one (`MessFoodingCollectionBulkRepository`), opened from the tab.
class MessFoodingCollectionProvider
    extends MessFoodingEntryProviderBase<MessFoodingCollectionModel> {
  final MessFoodingCollectionRepository _repository;

  MessFoodingCollectionProvider({
    required MessFoodingCollectionRepository repository,
  }) : _repository = repository;

  @override
  String get feature => PermissionFeature.messFoodingCollection;

  /// The umbrella `bulk_upload` (underscore — it grants every format) and one
  /// action per format, as the bulk viewset guards them.
  @override
  List<String> get extraPermissionActions => const [
    PermissionAction.bulkUploadSnakeCase,
    PermissionAction.bulkUploadExcel,
    PermissionAction.bulkUploadCsv,
    PermissionAction.bulkUploadJson,
  ];

  @override
  String get entryName => 'collection record';

  /// The formats the user may upload in. This backend's `bulk/options/` has no
  /// per-format list, so — as for the employee features — it is the permissions
  /// that decide.
  List<EmployeeBulkFormat> get bulkFormats => [
    for (final format in EmployeeBulkFormat.values)
      if (hasPermission(feature, PermissionAction.bulkUploadSnakeCase) ||
          hasPermission(feature, format.permissionAction))
        format,
  ];

  /// Any bulk grant opens the upload and its history (the backend lets every
  /// bulk action read the jobs).
  bool get hasBulkUploadPermission => bulkFormats.isNotEmpty;

  @override
  Future<PageResult<MessFoodingCollectionModel>> requestPage({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancelToken,
  }) async {
    final response = await _repository.fetchCollections(
      companyId: companyId,
      headerId: headerId,
      startDate: startDate,
      endDate: endDate,
      search: search,
      page: page,
      pageSize: pageSize,
      cancelToken: cancelToken,
    );
    return (
      items: response.results,
      count: response.page.count,
      totalPages: response.page.totalPages,
    );
  }

  @override
  int idOf(MessFoodingCollectionModel item) => item.id;

  @override
  Future<void> requestCreate(Map<String, dynamic> data) =>
      _repository.createCollection(data);

  @override
  Future<void> requestUpdate(int id, Map<String, dynamic> data) =>
      _repository.updateCollection(id, data);

  @override
  Future<void> requestDelete(int id) => _repository.deleteCollection(id);

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);
}
