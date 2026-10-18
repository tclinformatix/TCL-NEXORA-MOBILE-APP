import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/loan/loan_calculator_models.dart';
import '../../models/loan/loan_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/loanRepositories/loan_calculator_repository.dart';
import '../../repositories/loanRepositories/loan_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';

/// One calculation's outcome: running, and what it produced. There is no error
/// text — a failed run is a toast (the same message the web shows) and leaves
/// the card in its empty state.
class CalculationState<T> {
  final DataUiStatus status;
  final T? result;

  const CalculationState._(this.status, this.result);

  const CalculationState.idle() : this._(DataUiStatus.initial, null);
  const CalculationState.running() : this._(DataUiStatus.loading, null);
  const CalculationState.done(T result) : this._(DataUiStatus.loaded, result);

  bool get isRunning => status == DataUiStatus.loading;
}

/// State of the Loan Calculator: permissions, the company-scoped lookups the
/// Eligibility and Settlement tabs pick from, and the result of each of the
/// four calculations.
///
/// The Installment and Schedule tabs need no lookups at all. The lookups are
/// Loan Management's routes (`loan-management → view`), exactly as in the web —
/// so a user holding only `loan-calculator` still calculates, and the two
/// lookup tabs say plainly why they cannot offer their pickers.
///
/// The form values live in the tabs; what lives here is what must survive a
/// tab switch or a company change: the picked employee / loan type / loan
/// (cleared with the company, since they belong to it) and the results.
class LoanCalculatorProvider extends ChangeNotifier {
  final LoanCalculatorRepository _repository;
  final LoanManagementRepository _lookups;

  LoanCalculatorProvider({
    required LoanCalculatorRepository repository,
    required LoanManagementRepository lookups,
  }) : _repository = repository,
       _lookups = lookups;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCalculatePermission = false;
  // `loan-management → create`: the Apply button hands an eligible result to
  // the loan form, which is that feature's creation path.
  bool _canApply = false;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCalculatePermission => _hasCalculatePermission;
  bool get canApply => _canApply;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.loanCalculator,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.loanCalculator,
          PermissionAction.calculate,
        ),
        PermissionCheckRequest(
          PermissionFeature.loanManagement,
          PermissionAction.create,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      final isCalculator = result.feature == PermissionFeature.loanCalculator;
      if (isCalculator && result.action == PermissionAction.view) {
        _hasViewPermission = result.allowed;
      } else if (isCalculator && result.action == PermissionAction.calculate) {
        _hasCalculatePermission = result.allowed;
      } else if (result.action == PermissionAction.create) {
        _canApply = result.allowed;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Company and lookups ───────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<SalaryAdvanceCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  final PagedOptionList<SalaryAdvanceEmployeeOptionModel> _employees =
      PagedOptionList<SalaryAdvanceEmployeeOptionModel>();
  final PagedOptionList<LoanTypeOptionModel> _loanTypes =
      PagedOptionList<LoanTypeOptionModel>();

  DataUiStatus _loansStatus = DataUiStatus.initial;
  String? _loansError;
  List<LoanListItemModel> _settleableLoans = const [];

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<SalaryAdvanceCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  List<SalaryAdvanceEmployeeOptionModel> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;
  List<LoanTypeOptionModel> get loanTypes => _loanTypes.items;

  DataUiStatus get loansStatus => _loansStatus;
  String? get loansError => _loansError;

  /// The company's loans an early settlement can be quoted for.
  List<LoanListItemModel> get settleableLoans => _settleableLoans;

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
      final staticUtils = await _lookups.fetchUtils(static_: true);
      _companies = staticUtils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) await _loadCompanyScopedData();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    // Everything picked belongs to the company that was.
    clearEligibilityPicks();
    _selectedLoanId = null;
    _employees.reset();
    _loanTypes.reset();
    _settleableLoans = const [];
    _loansStatus = DataUiStatus.initial;
    notifyListeners();
    if (id != null) await _loadCompanyScopedData();
  }

  Future<void> _loadCompanyScopedData() async {
    await Future.wait([_fetchEligibilityOptions(), fetchSettleableLoans()]);
  }

  /// Employees and loan types share the company scope: one utils call.
  Future<void> _fetchEligibilityOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final result = await _lookups.fetchUtils(
        companyId: companyId,
        employee: true,
        loanType: true,
      );
      if (companyId != _selectedCompanyId) return;
      _employees.setPage(result.employees);
      _loanTypes.setPage(result.loanTypes);
    } catch (_) {
      // Non-fatal: the pickers just show no options.
    } finally {
      notifyListeners();
    }
  }

  Future<UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>?> _employeePage(
    int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final result = await _lookups.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: search,
        employeePageParams: pageParams,
      );
      return result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchEmployees(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return _employees.search(
      query,
      (s, p) => _employeePage(companyId, s, p),
      notifyListeners,
    );
  }

  Future<void> loadMoreEmployees() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return _employees.loadMore(
      (s, p) => _employeePage(companyId, s, p),
      notifyListeners,
    );
  }

  /// ACTIVE and DISBURSED loans — the two states payroll recovers from. The
  /// web asks for ACTIVE only, which leaves out a loan that has been paid out
  /// but not yet had its first deduction; its balance is just as settleable.
  Future<void> fetchSettleableLoans() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _loansStatus = DataUiStatus.loading;
    _loansError = null;
    notifyListeners();

    try {
      final pages = await Future.wait([
        for (final status in const ['ACTIVE', 'DISBURSED'])
          _lookups.fetchLoans(
            companyId: companyId,
            status: status,
            pageSize: 200,
          ),
      ]);
      if (companyId != _selectedCompanyId) return;
      _settleableLoans = [for (final page in pages) ...page.results]
        ..sort((a, b) => b.id.compareTo(a.id));
      _loansStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (companyId != _selectedCompanyId) return;
      _loansStatus = DataUiStatus.error;
      _loansError = e.message ?? 'Failed to load the active loans';
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _loansStatus = DataUiStatus.error;
      _loansError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── What is picked ────────────────────────────────────────────────────────

  String? _selectedEmployeeId;
  // Kept apart from the (searchable, pageable) option list so the pick, and
  // the name the Apply form shows for it, survive that list changing.
  SalaryAdvanceEmployeeOptionModel? _selectedEmployee;
  int? _selectedLoanTypeId;
  int? _selectedLoanId;

  String? get selectedEmployeeId => _selectedEmployeeId;
  SalaryAdvanceEmployeeOptionModel? get selectedEmployee => _selectedEmployee;
  int? get selectedLoanTypeId => _selectedLoanTypeId;
  int? get selectedLoanId => _selectedLoanId;

  LoanTypeOptionModel? get selectedLoanType {
    final id = _selectedLoanTypeId;
    if (id == null) return null;
    return loanTypes.where((t) => t.id == id).firstOrNull;
  }

  LoanListItemModel? get selectedLoan {
    final id = _selectedLoanId;
    if (id == null) return null;
    return _settleableLoans.where((l) => l.id == id).firstOrNull;
  }

  void selectEmployee(String? id) {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    _selectedEmployee = id == null
        ? null
        : employees.where((e) => e.employeeId == id).firstOrNull ??
              _selectedEmployee;
    // The old verdict was about someone else.
    _eligibility = const CalculationState.idle();
    notifyListeners();
  }

  void selectLoanType(int? id) {
    if (id == _selectedLoanTypeId) return;
    _selectedLoanTypeId = id;
    _eligibility = const CalculationState.idle();
    notifyListeners();
  }

  void selectLoan(int? id) {
    if (id == _selectedLoanId) return;
    _selectedLoanId = id;
    _settlement = const CalculationState.idle();
    notifyListeners();
  }

  void clearEligibilityPicks() {
    _selectedEmployeeId = null;
    _selectedEmployee = null;
    _selectedLoanTypeId = null;
    _eligibility = const CalculationState.idle();
  }

  // ── Results ───────────────────────────────────────────────────────────────
  //
  // A token per calculation: Clear (or a new run) while one is in flight must
  // not be overwritten by its late answer.

  CalculationState<LoanInstallmentResult> _installment =
      const CalculationState.idle();
  CalculationState<LoanScheduleResult> _schedule =
      const CalculationState.idle();
  CalculationState<LoanEligibilityResult> _eligibility =
      const CalculationState.idle();
  CalculationState<LoanSettlementResult> _settlement =
      const CalculationState.idle();
  final Map<String, int> _tokens = {};

  CalculationState<LoanInstallmentResult> get installment => _installment;
  CalculationState<LoanScheduleResult> get schedule => _schedule;
  CalculationState<LoanEligibilityResult> get eligibility => _eligibility;
  CalculationState<LoanSettlementResult> get settlement => _settlement;

  /// Runs [call], applying its outcome with [apply] unless the slice was
  /// cleared or re-run meanwhile. A failure is the web's toast.
  Future<void> _run<T>(
    String slice,
    Future<T> Function() call,
    void Function(CalculationState<T>) apply,
    String failureMessage,
  ) async {
    final token = _tokens[slice] = (_tokens[slice] ?? 0) + 1;
    apply(CalculationState<T>.running());
    notifyListeners();

    try {
      final result = await call();
      if (token != _tokens[slice]) return;
      apply(CalculationState<T>.done(result));
    } on ApiException catch (e) {
      if (token != _tokens[slice]) return;
      apply(const CalculationState.idle());
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      if (token != _tokens[slice]) return;
      apply(const CalculationState.idle());
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
  }

  Future<void> calculateInstallment({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required LoanCalculationMethod method,
  }) => _run(
    'installment',
    () => _repository.calculateInstallment(
      loanAmount: loanAmount,
      interestRate: interestRate,
      totalInstallments: totalInstallments,
      method: method,
    ),
    (s) => _installment = s,
    'The calculation could not be completed',
  );

  Future<void> generateSchedule({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required String startDate,
    required LoanCalculationMethod method,
  }) => _run(
    'schedule',
    () => _repository.generateSchedule(
      loanAmount: loanAmount,
      interestRate: interestRate,
      totalInstallments: totalInstallments,
      startDate: startDate,
      method: method,
    ),
    (s) => _schedule = s,
    'The schedule could not be generated',
  );

  Future<void> checkEligibility({
    required String requestedAmount,
    int? totalInstallments,
  }) {
    final employeeId = _selectedEmployeeId;
    final loanTypeId = _selectedLoanTypeId;
    if (employeeId == null || loanTypeId == null) return Future.value();
    return _run(
      'eligibility',
      () => _repository.checkEligibility(
        employeeId: employeeId,
        loanTypeId: loanTypeId,
        requestedAmount: requestedAmount,
        totalInstallments: totalInstallments,
      ),
      (s) => _eligibility = s,
      'The eligibility check could not be completed',
    );
  }

  Future<void> calculateEarlySettlement({
    required String settlementDate,
    required String penaltyRate,
  }) {
    final loanId = _selectedLoanId;
    if (loanId == null) return Future.value();
    return _run(
      'settlement',
      () => _repository.calculateEarlySettlement(
        loanId: loanId,
        settlementDate: settlementDate,
        penaltyRate: penaltyRate,
      ),
      (s) => _settlement = s,
      'The settlement could not be calculated',
    );
  }

  /// Drops one tab's result (the tab's Clear button), cancelling a run in
  /// flight.
  void clearResult(String slice) {
    _tokens[slice] = (_tokens[slice] ?? 0) + 1;
    switch (slice) {
      case 'installment':
        _installment = const CalculationState.idle();
      case 'schedule':
        _schedule = const CalculationState.idle();
      case 'eligibility':
        _eligibility = const CalculationState.idle();
        clearEligibilityPicks();
      case 'settlement':
        _settlement = const CalculationState.idle();
        _selectedLoanId = null;
    }
    notifyListeners();
  }

  // ── Apply for the loan ────────────────────────────────────────────────────

  /// Creates the Draft the Apply form built, through Loan Management's own
  /// create route — so nothing here can raise a loan that list would consider
  /// invalid. Toasts either way; returns whether it was created.
  Future<bool> createLoan(Map<String, dynamic> data) async {
    try {
      await _lookups.createLoan(data);
      CustomToast.showToast(
        'Loan application created successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the loan application',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _employees.reset();
    _loanTypes.reset();
    _loansStatus = DataUiStatus.initial;
    _loansError = null;
    _settleableLoans = const [];
    _selectedEmployeeId = null;
    _selectedEmployee = null;
    _selectedLoanTypeId = null;
    _selectedLoanId = null;
    _installment = const CalculationState.idle();
    _schedule = const CalculationState.idle();
    _eligibility = const CalculationState.idle();
    _settlement = const CalculationState.idle();
    _tokens.updateAll((_, v) => v + 1);
  }
}
