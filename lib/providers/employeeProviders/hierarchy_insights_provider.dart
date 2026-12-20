import 'package:material_ui/material_ui.dart';

import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../common/paged_list.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Analytics & Integrity screen: the company's headline reporting
/// figures and the integrity check, each with its own status so one failing never
/// blanks the other. The only thing either depends on is the company.
///
/// Every integrity section is a list of its own that reads on as the user
/// scrolls. The endpoint answers all of them in each response, each at the page
/// its `<key>_page` asks for, so the first pages come from one request.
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

  /// The first page of every section comes in one answer; each section's list
  /// takes its rows from it and reads its own next pages.
  Future<HierarchyIntegrity>? _report;
  late final Map<HierarchyIssueKind, PagedList<HierarchyIssueRow>> _issues = {
    for (final kind in HierarchyIssueKind.values)
      kind: PagedList<HierarchyIssueRow>(
        fetch: (page, pageSize, cancel) => _fetchIssues(kind, page, pageSize),
        // One employee can be listed for two managers or two levels.
        idOf: (row) => (row.employeeId, row.managerId, row.hierarchyLevel),
        notify: notifyListeners,
        failure: 'Failed to load the rest of the list',
      ),
  };

  int _analyticsSerial = 0;
  int _integritySerial = 0;

  HierarchyAnalytics? get analytics => _analytics;
  HierarchyIntegrity? get integrity => _integrity;
  PagedList<HierarchyIssueRow> issuesOf(HierarchyIssueKind kind) =>
      _issues[kind]!;

  /// Problems found, across every section (not the rows on the pages).
  int get issueCount => _integrity?.issueCount ?? 0;

  HierarchyIssueSection sectionOf(HierarchyIssueKind kind) =>
      _integrity?.section(kind) ?? const HierarchyIssueSection();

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

  /// Runs the integrity check, with the first rows of every section.
  Future<void> fetchIntegrity() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final serial = ++_integritySerial;
    _integrityStatus = DataUiStatus.loading;
    _integrityError = null;
    final report = _report = repository.fetchIntegrity(
      companyId: companyId,
      pageSize: PagedList.defaultPageSize,
    );
    notifyListeners();

    try {
      final result = await report;
      if (serial != _integritySerial) return;
      _integrity = result;
      await Future.wait([for (final list in _issues.values) list.refresh()]);
      if (serial != _integritySerial) return;
      _integrityStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _integritySerial) return;
      _integrityStatus = DataUiStatus.error;
      _integrityError = e.message ?? 'Failed to run the integrity check';
    } catch (_) {
      if (serial != _integritySerial) return;
      _integrityStatus = DataUiStatus.error;
      _integrityError = employeeNetworkError;
    }
    notifyListeners();
  }

  Future<PageResult<HierarchyIssueRow>> _fetchIssues(
    HierarchyIssueKind kind,
    int page,
    int pageSize,
  ) async {
    final result = page == 1
        ? await _report!
        : await repository.fetchIntegrity(
            companyId: _selectedCompanyId!,
            pageSize: pageSize,
            pages: {kind: page},
          );
    final section = result.section(kind);
    return (
      items: section.rows,
      count: section.count,
      totalPages: section.totalPages,
    );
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
    _report = null;
    for (final list in _issues.values) {
      list.reset();
    }
    _analyticsStatus = DataUiStatus.initial;
    _integrityStatus = DataUiStatus.initial;
    _analyticsError = null;
    _integrityError = null;
  }

  void resetDataAndState() {
    resetPermissions();
    _clearReports();

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;

    notifyListeners();
  }
}
