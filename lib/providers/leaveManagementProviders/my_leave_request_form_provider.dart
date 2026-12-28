
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import '../../utils/common_primitives.dart';
import 'paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Option + preview state for `MyLeaveRequestFormModal`, kept apart from the
/// list and details providers so the same modal works identically whether it
/// is opened from the list screen (create) or the details screen (edit),
/// without disturbing either one's state (same split as
/// `SignatoryLayerFormProvider`).
class MyLeaveRequestFormProvider extends SafeChangeNotifier {
  final MyLeaveRequestRepository _repository;

  MyLeaveRequestFormProvider({required MyLeaveRequestRepository repository})
    : _repository = repository;

  // ── Leave policy options (create only) ───────────────────────────────────

  final _policies = PagedOptionList<EmployeeLeaveEligiblePolicyModel>();
  bool _policiesLoading = false;
  int? _policiesCompanyId;

  List<EmployeeLeaveEligiblePolicyModel> get policies => _policies.items;
  bool get policiesLoading => _policiesLoading;
  bool get policiesHasMore => _policies.hasMore;
  bool get policiesLoadingMore => _policies.isLoadingMore;

  Future<UtilsPaginatedList<EmployeeLeaveEligiblePolicyModel>?> _fetchPolicies(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _policiesCompanyId;
    if (companyId == null) return null;
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: search,
        leavePageParams: pageParams,
      );
      return result.leavePolicies ?? UtilsPaginatedList.initial();
    } catch (_) {
      return null;
    }
  }

  /// Loads the first page of policies for [companyId], discarding whatever was
  /// loaded for a previous company.
  Future<void> loadPolicies({required int companyId}) async {
    _policiesCompanyId = companyId;
    _policies.reset();
    _policiesLoading = true;
    notifyListeners();
    final page = await _fetchPolicies(null, null);
    if (_policiesCompanyId != companyId) return;
    _policies.setPage(page);
    _policiesLoading = false;
    notifyListeners();
  }

  Future<void> searchPolicies(String query) =>
      _policies.search(query, _fetchPolicies, notifyListeners);

  Future<void> loadMorePolicies() =>
      _policies.loadMore(_fetchPolicies, notifyListeners);

  // ── Balance breakdown (create only) ──────────────────────────────────────

  DataUiStatus _breakdownStatus = DataUiStatus.initial;
  EmployeeLeavePolicyBreakdownModel? _breakdown;

  DataUiStatus get breakdownStatus => _breakdownStatus;
  EmployeeLeavePolicyBreakdownModel? get breakdown => _breakdown;

  Future<void> fetchBreakdown({
    required int companyId,
    required int leavePolicyId,
  }) async {
    _breakdownStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _breakdown = await _repository.fetchPolicyBreakdown(
        companyId: companyId,
        leavePolicyId: leavePolicyId,
      );
      _breakdownStatus = DataUiStatus.loaded;
    } catch (_) {
      _breakdown = null;
      _breakdownStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  void clearBreakdown() {
    _breakdown = null;
    _breakdownStatus = DataUiStatus.initial;
    notifyListeners();
  }

  // ── Duration / eligibility preview (create + edit) ───────────────────────

  DataUiStatus _previewStatus = DataUiStatus.initial;
  EmployeeLeaveRequestPreviewModel? _preview;
  int _previewToken = 0;

  DataUiStatus get previewStatus => _previewStatus;
  EmployeeLeaveRequestPreviewModel? get preview => _preview;

  Future<void> fetchPreview({
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    int? leaveRequestId,
  }) async {
    final token = ++_previewToken;
    _previewStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.fetchPreview(
        leavePolicyId: leavePolicyId,
        leaveStartDate: leaveStartDate,
        leaveEndDate: leaveEndDate,
        leaveRequestId: leaveRequestId,
      );
      if (token != _previewToken) return;
      _preview = result;
      _previewStatus = DataUiStatus.loaded;
    } catch (_) {
      if (token != _previewToken) return;
      _preview = null;
      _previewStatus = DataUiStatus.error;
    } finally {
      if (token == _previewToken) notifyListeners();
    }
  }

  void clearPreview() {
    _previewToken++;
    _preview = null;
    _previewStatus = DataUiStatus.initial;
    notifyListeners();
  }

  /// Clears everything; call before opening the modal so it never shows the
  /// previous session's options or preview.
  void reset() {
    _policies.reset();
    _policiesLoading = false;
    _policiesCompanyId = null;
    _breakdown = null;
    _breakdownStatus = DataUiStatus.initial;
    _previewToken++;
    _preview = null;
    _previewStatus = DataUiStatus.initial;
  }
}
