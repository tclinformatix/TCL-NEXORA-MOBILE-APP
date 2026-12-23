import '../../models/permission_models.dart';
import '../../models/procurementManagement/procurement_accounting_config_models.dart';
import '../../repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';
import 'procurement_accounting_config_options.dart';

/// The procurement accounting configuration of one company at a time.
class ProcurementAccountingConfigProvider extends ErpCompanyProvider {
  ProcurementAccountingConfigProvider(
    ProcurementAccountingConfigRepository super.repository,
  );

  @override
  ProcurementAccountingConfigRepository get repository =>
      super.repository as ProcurementAccountingConfigRepository;

  static const feature = PermissionFeature.procurementAccountingConfig;

  @override
  String get utilsEndpoint => ApiEndpoints.procurementConfigUtils;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(feature, action),
  ];

  bool get canView => can(feature, PermissionAction.view);

  /// The server takes either permission for the one write.
  bool get canSave =>
      can(feature, PermissionAction.create) ||
      can(feature, PermissionAction.update);
  bool get canViewHistory => can(feature, PermissionAction.auditView);
  bool get canViewAllHistory => can(feature, PermissionAction.auditViewModel);

  late final options = ProcurementAccountingConfigOptions(repository);

  /// Asks only whether the company has an accounting configuration.
  late final _probe = options.newAccountPicker();

  bool get noAccountingConfig => options.noAccountingConfig;

  DataUiStatus configStatus = DataUiStatus.initial;
  String? configError;
  AccountingConfigRecord? record;
  int _token = 0;

  @override
  void dispose() {
    options.dispose();
    super.dispose();
  }

  @override
  Future<void> loadCompanyOptions() async {
    options.companyId = companyId;
    await Future.wait([loadConfig(), _probe.load()]);
  }

  Future<void> loadConfig() async {
    final company = companyId;
    if (company == null) return;
    final token = ++_token;
    configStatus = DataUiStatus.loading;
    configError = null;
    notifyListeners();
    try {
      final loaded = await repository.fetchConfig(company);
      if (token != _token) return;
      record = loaded;
      configStatus = loaded == null ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (token != _token) return;
      record = null;
      configStatus = DataUiStatus.error;
      configError = erpErrorText(
        e,
        'Failed to load the procurement accounting configuration',
      );
    }
    notifyListeners();
  }

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    record = null;
    configStatus = DataUiStatus.loading;
    options.noAccountingConfig = false;
    _probe.reset();
    notifyListeners();
    await loadCompanyOptions();
  }

  /// Whether the server took the configuration; the page then shows what it
  /// saved.
  Future<bool> saveConfig(AccountingConfigDraft draft) async {
    final company = companyId;
    if (company == null) return false;
    AccountingConfigRecord? saved;
    final done = await save(
      () async {
        saved = await repository.save(companyId: company, draft: draft);
      },
      done: 'Procurement accounting configuration saved successfully.',
      failed: 'Failed to save the procurement accounting configuration',
    );
    if (done && company == companyId) {
      record = saved;
      configStatus = DataUiStatus.loaded;
      notifyListeners();
    }
    return done;
  }
}
