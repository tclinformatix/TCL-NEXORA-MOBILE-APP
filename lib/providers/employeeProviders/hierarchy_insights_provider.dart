
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Analytics & Integrity screen: the company's headline reporting
/// figures and the integrity check, each with its own status so one failing never
/// blanks the other. The only thing either depends on is the company.
///
/// Every integrity section is a paginated list of its own. The endpoint answers
/// all of them in each response, each at the page its `<key>_page` asks for and
/// all of them [pageSize] rows long, so paging one section asks again with every
/// section's current page; a section other than the one being paged keeps what it
/// shows because the page it asks for has not changed.
class HierarchyInsightsProvider extends SafeChangeNotifier
    with EmployeePermissionsMixin, HierarchyPermissionsMixin {
  final EmployeeHierarchyRepository repository;

  HierarchyInsightsProvider({required this.repository});

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _analyticsStatus = DataUiStatus.initial;
  DataUiStatus _integrityStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _analyticsError;
  String? _integrityError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get analyticsStatus => _analyticsStatus;
  DataUiStatus get integrityStatus => _integrityStatus;
  String? get utilsError => _utilsError;
  String? get analyticsError => _analyticsError;
  String? get integrityError => _integrityError;

  // ── Company ───────────────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  int? _selectedCompanyId;

  List<EmployeeCompanyOption> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  EmployeeCompanyOption? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  HierarchyAnalytics? _analytics;
  HierarchyIntegrity? _integrity;
  final Map<HierarchyIssueKind, int> _pages = {};
  int _pageSize = PaginationUtils.defaultPageSize;

  /// The section a page change is loading, which keeps showing its rows under a
  /// spinner instead of going blank.
  HierarchyIssueKind? _loadingSection;

  int _analyticsSerial = 0;
  int _integritySerial = 0;

  HierarchyAnalytics? get analytics => _analytics;
  HierarchyIntegrity? get integrity => _integrity;
  int get pageSize => _pageSize;
  HierarchyIssueKind? get loadingSection => _loadingSection;

  /// Problems found, across every section (not the rows on the pages).
  int get issueCount => _integrity?.issueCount ?? 0;

  HierarchyIssueSection sectionOf(HierarchyIssueKind kind) =>
      _integrity?.section(kind) ?? const HierarchyIssueSection();

  int pageOf(HierarchyIssueKind kind) => _pages[kind] ?? sectionOf(kind).page;
  int totalPagesOf(HierarchyIssueKind kind) {
    final total = sectionOf(kind).totalPages;
    return total < 1 ? 1 : total;
  }

  bool canGoPrevious(HierarchyIssueKind kind) => pageOf(kind) > 1;
  bool canGoNext(HierarchyIssueKind kind) => pageOf(kind) < totalPagesOf(kind);

  // ── Utils / company selection ─────────────────────────────────────────────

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
      final utils = await repository.fetchStaticUtils();
      _companies = utils.companies;
      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = employeeNetworkError;
      notifyListeners();
      return;
    }

    await fetchAll();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _clearReports();
    notifyListeners();
    await fetchAll();
  }

  /// Back to the first company.
  Future<void> resetFilters() async {
    final first = _companies.firstOrNull?.id;
    if (first == _selectedCompanyId) return;
    await selectCompany(first);
  }

  // ── Reports ───────────────────────────────────────────────────────────────

  /// Reads the analytics and runs the integrity check from the first page.
  Future<void> fetchAll() async {
    if (_selectedCompanyId == null || !hasAnalysisPermission) return;
    _pages.clear();
    await Future.wait([fetchAnalytics(), fetchIntegrity()]);
  }

  Future<void> fetchAnalytics() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final serial = ++_analyticsSerial;
    _analyticsStatus = DataUiStatus.loading;
    _analyticsError = null;
    notifyListeners();

    try {
      final result = await repository.fetchAnalytics(companyId: companyId);
      if (serial != _analyticsSerial) return;
      _analytics = result;
      _analyticsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _analyticsSerial) return;
      _analyticsStatus = DataUiStatus.error;
      _analyticsError = e.message ?? 'Failed to load the reporting analytics';
    } catch (_) {
      if (serial != _analyticsSerial) return;
      _analyticsStatus = DataUiStatus.error;
      _analyticsError = employeeNetworkError;
    }
    notifyListeners();
  }

  /// Runs the integrity check at the pages held now. With [section] only that
  /// section is shown as loading (a page change); without, the whole report is.
  Future<void> fetchIntegrity({HierarchyIssueKind? section}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final serial = ++_integritySerial;
    _loadingSection = section;
    if (section == null) _integrityStatus = DataUiStatus.loading;
    _integrityError = null;
    notifyListeners();

    try {
      final result = await repository.fetchIntegrity(
        companyId: companyId,
        pageSize: _pageSize,
        pages: Map.of(_pages),
      );
      if (serial != _integritySerial) return;
      _integrity = result;
      // A page past the end comes back as the last page; follow what was served.
      for (final kind in HierarchyIssueKind.values) {
        _pages[kind] = result.section(kind).page;
      }
      _integrityStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _integritySerial) return;
      _integrityStatus = section == null
          ? DataUiStatus.error
          : DataUiStatus.loaded;
      _integrityError = e.message ?? 'Failed to run the integrity check';
      if (section != null) {
        CustomToast.showToast(_integrityError!, type: ToastType.error);
      }
    } catch (_) {
      if (serial != _integritySerial) return;
      _integrityStatus = section == null
          ? DataUiStatus.error
          : DataUiStatus.loaded;
      _integrityError = employeeNetworkError;
      if (section != null) {
        CustomToast.showToast(_integrityError!, type: ToastType.error);
      }
    }
    _loadingSection = null;
    notifyListeners();
  }

  Future<void> goToPage(HierarchyIssueKind kind, int page) async {
    if (page < 1 || page > totalPagesOf(kind)) return;
    _pages[kind] = page;
    await fetchIntegrity(section: kind);
  }

  Future<void> goToFirstPage(HierarchyIssueKind kind) => goToPage(kind, 1);
  Future<void> goToPreviousPage(HierarchyIssueKind kind) =>
      goToPage(kind, pageOf(kind) - 1);
  Future<void> goToNextPage(HierarchyIssueKind kind) =>
      goToPage(kind, pageOf(kind) + 1);
  Future<void> goToLastPage(HierarchyIssueKind kind) =>
      goToPage(kind, totalPagesOf(kind));

  /// One page size for every section: the endpoint takes a single
  /// `issue_page_size`, so changing it puts every section back on its first page.
  Future<void> changePageSize(HierarchyIssueKind kind, int value) async {
    if (value == _pageSize) return;
    _pageSize = value;
    _pages.clear();
    await fetchIntegrity(section: kind);
  }

  // ── Fix ───────────────────────────────────────────────────────────────────

  /// Moves every direct report of [fromManagerId] to [toManagerId] (null leaves
  /// them without a manager), then runs the report again. True when it went
  /// through; a refusal is toasted with the backend's words.
  Future<bool> reassignManager({
    required String fromManagerId,
    String? toManagerId,
  }) async {
    var ok = false;
    try {
      final message = await repository.reassignManager(
        fromManagerId: fromManagerId,
        toManagerId: toManagerId,
      );
      CustomToast.showToast(
        message ?? 'Direct reports reassigned',
        type: ToastType.success,
      );
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to reassign the direct reports',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (ok) await fetchAll();
    return ok;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void _clearReports() {
    _analyticsSerial++;
    _integritySerial++;
    _analytics = null;
    _integrity = null;
    _pages.clear();
    _loadingSection = null;
    _analyticsStatus = DataUiStatus.initial;
    _integrityStatus = DataUiStatus.initial;
    _analyticsError = null;
    _integrityError = null;
  }

  void resetDataAndState() {
    resetPermissions();
    _clearReports();
    _pageSize = PaginationUtils.defaultPageSize;

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;

    notifyListeners();
  }
}
