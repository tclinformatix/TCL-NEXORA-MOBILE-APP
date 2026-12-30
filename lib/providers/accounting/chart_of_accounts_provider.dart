import 'dart:developer';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_saver/file_saver.dart';
import 'package:provider/provider.dart';

import '../../models/accounting/chart_of_accounts_models.dart';
import '../../models/accounting/configuration/accounting_config_company_model.dart';
import '../../models/permission_models.dart';
import '../../repositories/accountingRepositories/chart_of_accounts_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/common_primitives.dart';
import '../../utils/error_message.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The chart of accounts as a lazily filled tree: roots first, each node's
/// children fetched the first time it is opened and kept after that. The
/// account type and "show inactive" filters apply to the tree and the export;
/// a search ignores them, as the web's does.
class ChartOfAccountsProvider extends SafeChangeNotifier {
  final ChartOfAccountsRepository _repository;
  final DownloadManager? _downloadManager;

  ChartOfAccountsProvider({
    required ChartOfAccountsRepository repository,
    DownloadManager? downloadManager,
  }) : _repository = repository,
       _downloadManager = downloadManager;

  bool _hasViewPermission = false;
  bool get hasViewPermission => _hasViewPermission;

  bool _canExport = false;
  bool _canExportJson = false;

  /// JSON is the raw data, so it needs `export-json` on top of `export`.
  List<ChartOfAccountsExportFormat> get exportFormats => [
    if (_canExport)
      for (final format in ChartOfAccountsExportFormat.values)
        if (format != ChartOfAccountsExportFormat.json || _canExportJson)
          format,
  ];

  List<String> _accountTypes = const [];
  List<String> get accountTypes => _accountTypes;
  String? _accountType;

  /// The type filtered by, as the server spells it (`ASSET`).
  String? get accountType => _accountType;
  bool _showInactive = false;
  bool get showInactive => _showInactive;
  bool get hasFilters => _accountType != null || _showInactive || searchMode;

  DataUiStatus _companiesStatus = DataUiStatus.initial;
  String? _companiesError;
  List<AccountingConfigCompanyModel> _companies = const [];
  String? _selectedCompanyUuid;

  DataUiStatus get companiesStatus => _companiesStatus;
  String? get companiesError => _companiesError;
  List<AccountingConfigCompanyModel> get companies => _companies;
  String? get selectedCompanyUuid => _selectedCompanyUuid;
  AccountingConfigCompanyModel? get selectedCompany {
    for (final c in _companies) {
      if (c.id == _selectedCompanyUuid) return c;
    }
    return null;
  }

  DataUiStatus _treeStatus = DataUiStatus.initial;
  String? _treeError;
  DataUiStatus get treeStatus => _treeStatus;
  String? get treeError => _treeError;

  AccountTreeRoots _roots = const AccountTreeRoots();
  AccountTreeRoots get roots => _roots;

  final Map<String, List<AccountTreeNode>> _children = {};
  final Set<String> _expanded = {};
  final Set<String> _loadingChildren = {};
  final Map<String, String> _childErrors = {};

  /// Children of [id], or null while they have not been loaded.
  List<AccountTreeNode>? childrenOf(String id) => _children[id];
  bool isExpanded(String id) => _expanded.contains(id);
  bool isLoadingChildren(String id) => _loadingChildren.contains(id);
  String? childErrorOf(String id) => _childErrors[id];

  String _query = '';
  String get query => _query;
  bool get searchMode => _query.isNotEmpty;

  /// Moves on whenever the tree is replaced, so a late answer is dropped.
  int _generation = 0;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.chartOfAccounts,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.chartOfAccounts,
          PermissionAction.export,
        ),
        PermissionCheckRequest(
          PermissionFeature.chartOfAccounts,
          PermissionAction.exportJson,
        ),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );
    bool allowed(String action) =>
        results.any((r) => r.action == action && r.allowed);
    _hasViewPermission = allowed(PermissionAction.view);
    _canExport = allowed(PermissionAction.export);
    _canExportJson = allowed(PermissionAction.exportJson);
    notifyListeners();
  }

  /// Companies, then the first company's tree when none is picked yet.
  Future<void> load({bool force = false}) async {
    if (!force && _companiesStatus == DataUiStatus.loading) return;
    _companiesStatus = DataUiStatus.loading;
    _companiesError = null;
    notifyListeners();
    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _accountTypes = utils.accountTypes;
      _companiesStatus = _companies.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      if (_selectedCompanyUuid == null || selectedCompany == null) {
        _selectedCompanyUuid = _companies.isEmpty ? null : _companies.first.id;
      }
    } catch (e) {
      log(e.toString(), name: 'ChartOfAccountsProvider.load');
      _companiesStatus = DataUiStatus.error;
      _companiesError = describeError(e);
    }
    notifyListeners();
    if (_selectedCompanyUuid != null) await fetchTree();
  }

  Future<void> selectCompany(String? uuid) async {
    if (uuid == _selectedCompanyUuid) return;
    _selectedCompanyUuid = uuid;
    _query = '';
    _resetTree();
    notifyListeners();
    if (uuid != null) await fetchTree();
  }

  Future<void> setAccountType(String? type) async {
    if (type == _accountType) return;
    _accountType = type;
    await _applyFilters();
  }

  Future<void> setShowInactive(bool value) async {
    if (value == _showInactive) return;
    _showInactive = value;
    await _applyFilters();
  }

  /// Back to every type, active accounts only, and no search.
  Future<void> resetFilters() async {
    _accountType = null;
    _showInactive = false;
    _query = '';
    notifyListeners();
    await fetchTree();
  }

  /// Search results do not depend on the filters; they apply once it is cleared.
  Future<void> _applyFilters() async {
    notifyListeners();
    if (!searchMode) await fetchTree();
  }

  void _resetTree() {
    _generation++;
    _roots = const AccountTreeRoots();
    _children.clear();
    _expanded.clear();
    _loadingChildren.clear();
    _childErrors.clear();
    _treeStatus = DataUiStatus.initial;
    _treeError = null;
  }

  Future<void> fetchTree() async {
    final company = _selectedCompanyUuid;
    if (company == null) return;
    _resetTree();
    _query = '';
    _treeStatus = DataUiStatus.loading;
    notifyListeners();
    final generation = _generation;
    try {
      final roots = await _repository.fetchRoots(
        companyUuid: company,
        accountType: _accountType,
        showInactive: _showInactive,
      );
      if (generation != _generation) return;
      _roots = roots;
      _treeStatus = roots.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (generation != _generation) return;
      log(e.toString(), name: 'ChartOfAccountsProvider.fetchTree');
      _treeStatus = DataUiStatus.error;
      _treeError = describeError(e);
    }
    notifyListeners();
  }

  /// Opens or closes [node], fetching its children the first time.
  Future<void> toggle(AccountTreeNode node) async {
    if (_expanded.remove(node.id)) {
      notifyListeners();
      return;
    }
    _expanded.add(node.id);
    notifyListeners();
    if (_children.containsKey(node.id) || !node.hasChildren) return;
    final company = _selectedCompanyUuid;
    if (company == null) return;
    _loadingChildren.add(node.id);
    _childErrors.remove(node.id);
    notifyListeners();
    final generation = _generation;
    try {
      final children = await _repository.fetchChildren(
        companyUuid: company,
        parentId: node.id,
        accountType: _accountType,
        showInactive: _showInactive,
      );
      if (generation != _generation) return;
      _children[node.id] = children;
    } catch (e) {
      if (generation != _generation) return;
      log(e.toString(), name: 'ChartOfAccountsProvider.toggle');
      _childErrors[node.id] = describeError(e);
      _expanded.remove(node.id);
    }
    _loadingChildren.remove(node.id);
    notifyListeners();
  }

  /// Server-side search: the matches and their ancestors replace the tree,
  /// with the path to every match open. An empty [text] goes back to the tree.
  Future<void> search(String text) async {
    final q = text.trim();
    final company = _selectedCompanyUuid;
    if (company == null) return;
    if (q.isEmpty) {
      if (searchMode) await fetchTree();
      return;
    }
    _query = q;
    _generation++;
    _treeStatus = DataUiStatus.loading;
    _treeError = null;
    notifyListeners();
    try {
      final found = await _repository.searchAccounts(
        companyUuid: company,
        query: q,
      );
      if (company != _selectedCompanyUuid || q != _query) return;
      _applySearch(found);
      _treeStatus = found.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (company != _selectedCompanyUuid || q != _query) return;
      log(e.toString(), name: 'ChartOfAccountsProvider.search');
      _treeStatus = DataUiStatus.error;
      _treeError = describeError(e);
    }
    notifyListeners();
  }

  void _applySearch(List<AccountTreeNode> found) {
    _children.clear();
    _expanded.clear();
    _loadingChildren.clear();
    _childErrors.clear();
    final ids = {for (final n in found) n.id};
    final mother = <AccountTreeNode>[];
    final entity = <String, List<AccountTreeNode>>{};
    for (final n in found) {
      final parent = n.parentId;
      if (parent != null && ids.contains(parent)) {
        (_children[parent] ??= []).add(n);
        _expanded.add(parent);
      } else if (n.referenceId != null) {
        (entity[n.referenceId!] ??= []).add(n);
      } else {
        mother.add(n);
      }
    }
    _roots = AccountTreeRoots(motherCoa: mother, entityCoa: entity);
  }

  bool _exporting = false;
  bool get isExporting => _exporting;

  /// The selected company's chart with the filters and [search]: a PDF opens
  /// in the device's viewer, Excel and JSON are saved to Downloads.
  Future<void> export(
    ChartOfAccountsExportFormat format, {
    String search = '',
  }) async {
    final company = _selectedCompanyUuid;
    final downloads = _downloadManager;
    if (_exporting || company == null || downloads == null) return;
    _exporting = true;
    notifyListeners();
    final url = _repository.exportUrl(
      format: format,
      companyUuid: company,
      accountType: _accountType,
      showInactive: _showInactive,
      search: search,
    );
    final fileName =
        'Chart_of_Accounts_${DateTime.now().millisecondsSinceEpoch}'
        '.${format.extension}';
    try {
      if (format == ChartOfAccountsExportFormat.pdf) {
        await downloads.openRemoteFile(url: url, fileName: fileName);
      } else {
        final result = await downloads.downloadToDownloads(
          url: url,
          fileName: fileName,
          mimeType: format == ChartOfAccountsExportFormat.excel
              ? MimeType.microsoftExcel
              : MimeType.json,
        );
        CustomToast.showToast(
          'Exported: ${result.fileName}',
          type: ToastType.success,
        );
      }
    } catch (e) {
      log(e.toString(), name: 'ChartOfAccountsProvider.export');
      CustomToast.showToast(
        format == ChartOfAccountsExportFormat.pdf
            ? 'Failed to open the PDF.'
            : 'Failed to export the chart of accounts.',
        type: ToastType.error,
      );
    }
    _exporting = false;
    notifyListeners();
  }
}
