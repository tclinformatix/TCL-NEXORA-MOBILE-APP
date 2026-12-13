import 'package:material_ui/material_ui.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../selection_mode_mixin.dart';
import 'payroll_paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Salary holds as a paginated, searchable list with a "release" selection
/// mode: either one run's holds (the run page's On Hold tab) or a whole
/// company's hold register.
///
/// Not registered app-wide: the run page owns one for its tab and the register
/// sheet creates one when it opens, so each starts clean and neither shows the
/// other's page, filter or ticks.
class PayrollHoldsProvider extends SafeChangeNotifier with SelectionModeMixin<int> {
  final PayrollDisbursementRepository _repository;

  /// Exactly one of these scopes the list.
  final int? runId;
  final int? companyId;

  /// Releasing is its own permission, held by the host screen (which may only
  /// learn it after the provider exists — see [setCanRelease]).
  bool canRelease;

  /// Told after holds were released, so the host can refresh what its totals
  /// were computed from.
  final VoidCallback? onChanged;

  PayrollHoldsProvider({
    required PayrollDisbursementRepository repository,
    this.runId,
    this.companyId,
    this.canRelease = false,
    this.onChanged,
    String? status,
  }) : assert(runId != null || companyId != null),
       _repository = repository,
       _status = status ?? '';

  void setCanRelease(bool value) {
    if (value == canRelease) return;
    canRelease = value;
    notifyListeners();
  }

  final PayrollPagedList<PayrollSalaryHold> _holds = PayrollPagedList();
  String _status;
  bool _releasing = false;

  DataUiStatus get listStatus => _holds.status;
  String? get listError => _holds.error;
  List<PayrollSalaryHold> get holds => _holds.items;
  int get currentPage => _holds.currentPage;
  int get totalPages => _holds.totalPages;
  int get totalHolds => _holds.count;
  int get pageSize => _holds.pageSize;
  String get searchQuery => _holds.search;
  bool get canGoPrevious => _holds.canGoPrevious;
  bool get canGoNext => _holds.canGoNext;

  /// `''` (all), [PayrollHoldStatus.active] or [PayrollHoldStatus.released].
  String get statusFilter => _status;
  bool get releasing => _releasing;

  /// Only a hold still in force can be released.
  List<PayrollSalaryHold> get activeHolds => [
    for (final h in _holds.items)
      if (h.isActive) h,
  ];
  Iterable<int> get selectableIds => activeHolds.map((h) => h.id);
  bool get hasActiveHolds => activeHolds.isNotEmpty;

  bool get allActiveSelected =>
      activeHolds.isNotEmpty && activeHolds.every((h) => isSelected(h.id));

  void resetDataAndState() {
    _holds.reset();
    resetSelectionMode();
    _releasing = false;
    notifyListeners();
  }

  Future<PayrollPagedResult<PayrollSalaryHold>> _page(
    int page,
    int pageSize,
    String search,
  ) async {
    final result = await _repository.fetchHolds(
      runId: runId,
      companyId: runId == null ? companyId : null,
      status: _status.isEmpty ? null : _status,
      search: search,
      page: page,
      pageSize: pageSize,
    );
    return (items: result.holds, page: result.page);
  }

  Future<void> fetch({int? page, bool silent = false}) {
    return _holds.load(
      _page,
      notifyListeners,
      page: page,
      silent: silent,
      failure: 'Failed to load the salary holds',
    );
  }

  Future<void> setStatusFilter(String value) async {
    if (value == _status) return;
    _status = value;
    exitSelectionMode();
    await fetch(page: 1);
  }

  Future<void> handleSearch(String query) {
    _holds.search = query.trim();
    return fetch(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> goToPage(int page) => _holds.goTo(page, _page, notifyListeners);
  Future<void> goToNextPage() => goToPage(currentPage + 1);
  Future<void> goToPreviousPage() => goToPage(currentPage - 1);
  Future<void> goToFirstPage() => goToPage(1);
  Future<void> goToLastPage() => goToPage(totalPages);
  Future<void> changePageSize(int value) =>
      _holds.changePageSize(value, _page, notifyListeners);

  // ── Selection ─────────────────────────────────────────────────────────────

  /// Starts the release selection, optionally with one hold ticked. A hold
  /// already released cannot be ticked.
  void startReleaseSelection([PayrollSalaryHold? hold]) {
    if (!canRelease) return;
    if (hold != null && !hold.isActive) return;
    enterSelectionMode(hold?.id);
  }

  void toggleHold(PayrollSalaryHold hold) {
    if (!hold.isActive) return;
    toggleSelection(hold.id);
  }

  /// Ticks every active hold on this page, or clears them when all are ticked.
  void toggleSelectAllOnPage() {
    if (allActiveSelected) {
      deselectAll();
    } else {
      selectAll({...selectedIds, ...selectableIds});
    }
  }

  // ── Release ───────────────────────────────────────────────────────────────

  /// Releases the ticked holds with [note]. Returns whether it worked; the
  /// selection mode ends only then, so a refusal keeps what was ticked.
  Future<bool> releaseSelected(String note) async {
    if (_releasing || selectedIds.isEmpty) return false;
    _releasing = true;
    notifyListeners();
    try {
      final message = await _repository.releaseHolds({
        'hold_ids': selectedIds.toList(),
        'note': note.trim(),
      });
      CustomToast.showToast(message, type: ToastType.success);
      exitSelectionMode();
      _releasing = false;
      await fetch(silent: true);
      onChanged?.call();
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not release the hold',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    _releasing = false;
    notifyListeners();
    return false;
  }
}
