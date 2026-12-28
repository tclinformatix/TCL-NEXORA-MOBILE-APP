import '../../models/common/erp_json.dart';
import '../../models/permission_models.dart';
import '../../models/procurementManagement/raised_requisition_models.dart';
import '../../repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_pickers.dart';
import '../../models/common/erp_utils_models.dart';

/// What the raised requisitions' filters and the raise form choose from.
class RaisedRequisitionOptions extends ErpOptionSource {
  RaisedRequisitionOptions(
    RaisedRequisitionRepository repository, {
    super.companyId,
  }) : super(repository, ApiEndpoints.raisedForPoUtils);

  /// The approved requisitions, which are the ones that can be raised.
  late final requisitions = picker<ErpOption>(
    'requisitions',
    (json) => ErpOption(
      id: erpText(json['id']),
      label: erpText(json['requisition_no']),
    ),
  );
}

class RaisedRequisitionListProvider
    extends ErpPagedListProvider<RaisedRequisitionRow> {
  RaisedRequisitionListProvider(RaisedRequisitionRepository super.repository);

  @override
  RaisedRequisitionRepository get repository =>
      super.repository as RaisedRequisitionRepository;

  @override
  late final RaisedRequisitionOptions options = RaisedRequisitionOptions(
    repository,
  );

  static const statusFilter = 'status';
  static const requisitionFilter = 'requisition';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  @override
  String get utilsEndpoint => ApiEndpoints.raisedForPoUtils;

  @override
  String get listFailure => 'Failed to load raised requisitions';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(
        PermissionFeature.raisedRequisitionsForPurchase,
        action,
      ),
  ];

  bool _may(String action) =>
      can(PermissionFeature.raisedRequisitionsForPurchase, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  /// How the filtered list divides by status. It arrives with every page and
  /// describes the whole list, not the pages loaded.
  RaisedStatistics statistics = const RaisedStatistics();

  @override
  Future<void> loadOptions() => options.requisitions.load();

  @override
  Object idOf(RaisedRequisitionRow row) => row.id;

  @override
  Future<ErpPage<RaisedRequisitionRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchRaised(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  @override
  void onPageLoaded(ErpPage<RaisedRequisitionRow> page) {
    final raw = page.raw['statistics'];
    if (raw is Map) {
      statistics = RaisedStatistics.fromJson(Map<String, dynamic>.from(raw));
    }
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteRaised(id),
      done: 'Raised requisition deleted',
      failed: 'Failed to delete the raised requisition',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }
}
