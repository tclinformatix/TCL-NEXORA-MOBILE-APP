import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The features that may read a letter. `bank-advice` is its own — a finance
/// user who handles bank correspondence and has no business inside payroll —
/// while a payroll-run user raised the letter and a disburser pays against it,
/// so the server lets all three in.
const List<String> bankAdviceViewFeatures = [
  PermissionFeature.bankAdvice,
  PermissionFeature.payrollRunManagement,
  PermissionFeature.payrollDisbursement,
];

/// Issuing, cancelling and deleting stay with the first two: whoever can raise
/// a letter for a run can withdraw it.
const List<String> bankAdviceWriteFeatures = [
  PermissionFeature.bankAdvice,
  PermissionFeature.payrollRunManagement,
];

/// What the signed-in user may do with bank advices, across the features that
/// grant it. Shared by the register and a letter's page, which check the same
/// set. The constructor-less shape lets a test grant without a `BuildContext`.
class BankAdvicePermissions {
  bool view = false;
  bool update = false;
  bool delete = false;

  /// Opening the layouts (`payroll-settings`) — the register's Templates icon.
  bool templates = false;

  /// Opening the run a letter belongs to in Payroll Disbursement.
  bool disbursement = false;

  Future<void> check(BuildContext context, {bool forceRefresh = false}) async {
    final permissions = context.read<PermissionsProvider>();
    final userId =
        permissions.loadedUserId ??
        context.read<AuthProvider>().currentUser!.username;

    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final feature in bankAdviceViewFeatures)
          PermissionCheckRequest(feature, PermissionAction.view),
        for (final feature in bankAdviceWriteFeatures) ...[
          PermissionCheckRequest(feature, PermissionAction.update),
          PermissionCheckRequest(feature, PermissionAction.delete),
        ],
        PermissionCheckRequest(
          PermissionFeature.payrollSettings,
          PermissionAction.view,
        ),
      ],
      userId: userId,
      forceRefresh: forceRefresh,
    );

    view = update = delete = templates = disbursement = false;
    for (final result in results) {
      if (!result.allowed) continue;
      switch (result.action) {
        case PermissionAction.view:
          if (result.feature == PermissionFeature.payrollSettings) {
            templates = true;
          } else {
            view = true;
            if (result.feature != PermissionFeature.bankAdvice) {
              disbursement = true;
            }
          }
        case PermissionAction.update:
          update = true;
        case PermissionAction.delete:
          delete = true;
      }
    }
  }
}

/// The Bank Advice register: every salary advice letter a company has raised,
/// filtered by status and date, searched by reference number.
///
/// Letters are *raised from a payroll run*, never here — the schedule has to
/// come from what payroll calculated or the letter stops being evidence of it
/// — so this lists, filters and opens.
class BankAdviceProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final BankAdviceRepository _repository;

  BankAdviceProvider({
    required BankAdviceRepository repository,
    BankAdvicePermissions? permissions,
  }) : _repository = repository,
       _permissions = permissions ?? BankAdvicePermissions();

  // ── Permissions ───────────────────────────────────────────────────────────

  final BankAdvicePermissions _permissions;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _permissions.view;
  bool get hasTemplatesPermission => _permissions.templates;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _permissions.check(context, forceRefresh: forceRefresh);
    } on ApiException {
      _permissions
        ..view = false
        ..templates = false;
    } catch (_) {
      _permissions
        ..view = false
        ..templates = false;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Companies ─────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<ModuleSettingsCompany> _companies = const [];
  int? _selectedCompanyId;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<ModuleSettingsCompany> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  ModuleSettingsCompany? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  String _status = '';
  String _fromDate = '';
  String _toDate = '';
  String _search = '';

  String get statusFilter => _status;
  String get fromDate => _fromDate;
  String get toDate => _toDate;
  String get searchQuery => _search;

  /// How many filters narrow the register beyond the company.
  int get activeFilterCount =>
      (_status.isNotEmpty ? 1 : 0) +
      (_fromDate.isNotEmpty ? 1 : 0) +
      (_toDate.isNotEmpty ? 1 : 0);

  bool get isFiltered => activeFilterCount > 0 || _search.isNotEmpty;

  // ── The register ──────────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<BankAdviceSummary> _advices = const [];
  int _listToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<BankAdviceSummary> get advices => _advices;
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'status': _status,
      'fromDate': _fromDate,
      'toDate': _toDate,
      'search': _search,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _status = (state['status'] as String?) ?? '';
    _fromDate = (state['fromDate'] as String?) ?? '';
    _toDate = (state['toDate'] as String?) ?? '';
    _search = (state['search'] as String?) ?? '';
    notifyListeners();
  }

  void resetDataAndState() {
    _listToken++;
    _permissions
      ..view = false
      ..update = false
      ..delete = false
      ..templates = false
      ..disbursement = false;
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _status = '';
    _fromDate = '';
    _toDate = '';
    _search = '';
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _advices = const [];
    notifyListeners();
  }

  /// Loads the companies, selects the first, then the register for it.
  ///
  /// The companies come from `payroll-settings`, which a user who holds only
  /// `bank-advice` lacks. Rather than lock them out of their own register, a
  /// refusal (or no company at all) lists everything the server lets them see.
  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      _companies = await _repository.fetchCompanies();
    } on ApiException catch (e) {
      if (e.statusCode == 403 || e.statusCode == 404) {
        _companies = const [];
      } else {
        _utilsStatus = DataUiStatus.error;
        _utilsError = e.message ?? 'Failed to load companies';
        notifyListeners();
        return;
      }
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
      return;
    }

    if (!_companies.any((c) => c.id == _selectedCompanyId)) {
      _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
    }
    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchAdvices();
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == null || companyId == _selectedCompanyId) return;
    _selectedCompanyId = companyId;
    notifyListeners();
    await fetchAdvices();
  }

  Future<void> setStatus(String value) async {
    _status = value;
    notifyListeners();
    await fetchAdvices();
  }

  Future<void> setDateRange({String? from, String? to}) async {
    _fromDate = from ?? _fromDate;
    _toDate = to ?? _toDate;
    notifyListeners();
    await fetchAdvices();
  }

  Future<void> resetFilters() async {
    _status = '';
    _fromDate = '';
    _toDate = '';
    _search = '';
    _selectedCompanyId = _companies.firstOrNull?.id;
    notifyListeners();
    await fetchAdvices();
  }

  Future<void> handleSearch(String query) async {
    final next = query.trim();
    if (next == _search) return;
    _search = next;
    await fetchAdvices();
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> fetchAdvices({bool silent = false}) async {
    final token = ++_listToken;
    if (!silent) {
      _listStatus = DataUiStatus.loading;
      _listError = null;
      notifyListeners();
    }
    try {
      final advices = await _repository.fetchAdvices(
        companyId: _selectedCompanyId,
        status: _status,
        fromDate: _fromDate,
        toDate: _toDate,
        search: _search,
      );
      if (token != _listToken) return;
      _advices = advices;
      _listStatus = advices.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load the bank advices';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  /// Pull-to-refresh, and "something changed on a letter's page".
  Future<void> refresh() => fetchAdvices(silent: true);
}
