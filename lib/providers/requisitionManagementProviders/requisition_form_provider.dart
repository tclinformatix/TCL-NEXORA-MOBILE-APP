
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The pickers of the create / edit requisition form. Owned by the open sheet,
/// so nothing of it outlives the form.
///
/// Projects, people and "From Store" belong to the company; "To Store" and the
/// cost center belong to the chosen project.
class RequisitionFormProvider extends SafeChangeNotifier {
  final RequisitionRepository _repository;

  RequisitionFormProvider({
    required RequisitionRepository repository,
    required this.companyId,
    String? projectCode,
  }) : _repository = repository,
       _projectCode = projectCode;

  final String companyId;
  String? _projectCode;
  bool _disposed = false;

  String? get projectCode => _projectCode;

  DataUiStatus _status = DataUiStatus.initial;
  DataUiStatus _projectStatus = DataUiStatus.initial;
  String? _error;

  /// The company's lists.
  DataUiStatus get status => _status;

  /// The chosen project's lists.
  DataUiStatus get projectStatus => _projectStatus;
  String? get error => _error;

  final projects = PagedOptionList<RequisitionProjectOption>();
  final employees = PagedOptionList<RequisitionOption>();
  final fromStores = PagedOptionList<RequisitionOption>();
  final toStores = PagedOptionList<RequisitionOption>();
  final costCenters = PagedOptionList<RequisitionOption>();

  Future<void> load() async {
    final project = _projectCode;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final blocks = await _repository.fetchUtilsBlocks(
        companyId: companyId,
        keys: const ['projects', 'employees', 'company_warehouse'],
      );
      projects.setPage(
        requisitionUtilsPage(blocks['projects'], RequisitionOption.project),
      );
      employees.setPage(
        requisitionUtilsPage(blocks['employees'], RequisitionOption.employee),
      );
      fromStores.setPage(
        requisitionUtilsPage(
          blocks['company_warehouse'],
          RequisitionOption.warehouse,
        ),
      );
      _status = DataUiStatus.loaded;
      _notify();
    } catch (e) {
      _status = DataUiStatus.error;
      _error = _message(e);
      _notify();
      return;
    }
    if (project != null) await selectProject(project);
  }

  Future<void> selectProject(String? code) async {
    _projectCode = code;
    toStores.reset();
    costCenters.reset();
    if (code == null) {
      _projectStatus = DataUiStatus.initial;
      _notify();
      return;
    }
    _projectStatus = DataUiStatus.loading;
    _notify();
    try {
      final blocks = await _repository.fetchUtilsBlocks(
        companyId: companyId,
        projectCode: code,
        keys: const ['warehouse', 'cost_center'],
      );
      if (code != _projectCode) return;
      toStores.setPage(
        requisitionUtilsPage(blocks['warehouse'], RequisitionOption.warehouse),
      );
      costCenters.setPage(
        requisitionUtilsPage(
          blocks['cost_center'],
          RequisitionOption.costCenter,
        ),
      );
      _projectStatus = DataUiStatus.loaded;
    } catch (e) {
      if (code != _projectCode) return;
      _projectStatus = DataUiStatus.error;
      _error = _message(e);
    }
    _notify();
  }

  String _message(Object e) => e is ApiException && e.message != null
      ? e.message!
      : 'Failed to load the form options';

  // ── Search and "Load More" ────────────────────────────────────────────────

  PagedOptionFetcher<T> _fetcher<T extends RequisitionOption>(
    String key,
    T Function(Map<String, dynamic>) parse, {
    bool ofProject = false,
  }) => (search, pageParams) async {
    try {
      return await _repository.fetchUtilsPage(
        companyId: companyId,
        projectCode: ofProject ? _projectCode : null,
        key: key,
        parse: parse,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  };

  PagedOptionFetcher<RequisitionProjectOption> get projectsFetcher =>
      _fetcher('projects', RequisitionOption.project);
  PagedOptionFetcher<RequisitionOption> get employeesFetcher =>
      _fetcher('employees', RequisitionOption.employee);
  PagedOptionFetcher<RequisitionOption> get fromStoresFetcher =>
      _fetcher('company_warehouse', RequisitionOption.warehouse);
  PagedOptionFetcher<RequisitionOption> get toStoresFetcher =>
      _fetcher('warehouse', RequisitionOption.warehouse, ofProject: true);
  PagedOptionFetcher<RequisitionOption> get costCentersFetcher =>
      _fetcher('cost_center', RequisitionOption.costCenter, ofProject: true);

  Future<void> search<T>(
    PagedOptionList<T> list,
    String query,
    PagedOptionFetcher<T> fetcher,
  ) => list.search(query, fetcher, _notify);

  Future<void> loadMore<T>(
    PagedOptionList<T> list,
    PagedOptionFetcher<T> fetcher,
  ) => list.loadMore(fetcher, _notify);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
