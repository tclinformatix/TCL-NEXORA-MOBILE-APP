import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/signatory_details_model.dart';
import '../../repositories/leaveManagementRepositories/employee_leave_management_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../signatory_details_provider.dart' show SignatoryDecisions;
import 'package:nexora/providers/safe_change_notifier.dart';

class EmployeeLeaveManagementDetailsProvider extends SafeChangeNotifier {
  final EmployeeLeaveManagementRepository _repository;

  EmployeeLeaveManagementDetailsProvider({
    required EmployeeLeaveManagementRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  DataUiStatus get permissionStatus => _permissionStatus;

  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasCancelPermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasExportPermission = false;
  bool _hasApprovePermission = false;
  bool _hasRejectPermission = false;
  bool _hasOverridePermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasCancelPermission => _hasCancelPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasRejectPermission;
  bool get hasOverridePermission => _hasOverridePermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    const feature = PermissionFeature.employeeLeaveManagement;
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(feature, PermissionAction.view),
        PermissionCheckRequest(feature, PermissionAction.update),
        PermissionCheckRequest(feature, PermissionAction.cancel),
        PermissionCheckRequest(feature, PermissionAction.auditView),
        PermissionCheckRequest(feature, PermissionAction.export),
        PermissionCheckRequest(feature, PermissionAction.approve),
        PermissionCheckRequest(feature, PermissionAction.reject),
        PermissionCheckRequest(feature, PermissionAction.override),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.cancel:
          _hasCancelPermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.export:
          _hasExportPermission = result.allowed;
          break;
        case PermissionAction.approve:
          _hasApprovePermission = result.allowed;
          break;
        case PermissionAction.reject:
          _hasRejectPermission = result.allowed;
          break;
        case PermissionAction.override:
          _hasOverridePermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  EmployeeLeaveRequestDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  EmployeeLeaveRequestDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load leave request details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Preview (duration recompute while editing dates) ────────────────────

  DataUiStatus _previewStatus = DataUiStatus.initial;
  EmployeeLeaveRequestPreviewModel? _requestPreview;

  DataUiStatus get previewStatus => _previewStatus;
  EmployeeLeaveRequestPreviewModel? get requestPreview => _requestPreview;

  Future<void> fetchPreview({
    required int leavePolicyId,
    required String employeeId,
    required String leaveStartDate,
    required String leaveEndDate,
    int? leaveRequestId,
  }) async {
    _previewStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _requestPreview = await _repository.fetchPreview(
        leavePolicyId: leavePolicyId,
        employeeId: employeeId,
        leaveStartDate: leaveStartDate,
        leaveEndDate: leaveEndDate,
        leaveRequestId: leaveRequestId,
      );
      _previewStatus = DataUiStatus.loaded;
    } catch (_) {
      _requestPreview = null;
      _previewStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  void clearPreview() {
    _requestPreview = null;
    _previewStatus = DataUiStatus.initial;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateLeaveRequest(
    int id, {
    required String employeeId,
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<int> removedDocumentIds = const [],
    List<PlatformFile> newDocuments = const [],
  }) async {
    bool success = false;
    try {
      await _repository.updateLeaveRequest(
        leaveRequestId: id,
        employeeId: employeeId,
        leavePolicyId: leavePolicyId,
        leaveStartDate: leaveStartDate,
        leaveEndDate: leaveEndDate,
        leaveReason: leaveReason,
        removedDocumentIds: removedDocumentIds,
        newDocuments: newDocuments,
      );
      CustomToast.showToast(
        'Leave request updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update leave request',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> cancelLeaveRequest(int id) async {
    bool success = false;
    try {
      await _repository.cancelLeaveRequest(id);
      CustomToast.showToast(
        'Leave request cancelled successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to cancel leave request',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  // ── Approval chain ────────────────────────────────────────────────────────

  /// The request's approval chain, narrowed to what this employee may actually
  /// call. The server's `can_*` flags say whose turn it is and what is open to
  /// them; leave's endpoints additionally demand the matching approve / reject /
  /// override feature permission (unlike ERP's and HRM's, which ask only that the
  /// caller is signed in), so a flag without its permission would be a button
  /// that is certain to be refused.
  Map<int, List<SignatoryDetailModel>> get approvals {
    final chain = _details?.approvals ?? const {};
    return {
      for (final layer in chain.entries)
        layer.key: [
          for (final entry in layer.value)
            entry.copyWithFlags(
              canApprove: entry.canApprove && _hasApprovePermission,
              canReject: entry.canReject && _hasRejectPermission,
              canOverrideApprove:
                  entry.canOverrideApprove && _hasOverridePermission,
              canOverrideReject:
                  entry.canOverrideReject && _hasOverridePermission,
            ),
        ],
    };
  }

  /// The four decisions the shared signatory section offers, run against
  /// leave's own endpoints.
  SignatoryDecisions get approvalDecisions => SignatoryDecisions(
    approve: (entry, comments) => decideApproval(
      entry,
      EmployeeLeaveApprovalAction.approve,
      comments,
    ),
    reject: (entry, comments) => decideApproval(
      entry,
      EmployeeLeaveApprovalAction.reject,
      comments,
    ),
    overrideApprove: (entry, comments) => decideApproval(
      entry,
      EmployeeLeaveApprovalAction.overrideApprove,
      comments,
    ),
    overrideReject: (entry, comments) => decideApproval(
      entry,
      EmployeeLeaveApprovalAction.overrideReject,
      comments,
    ),
  );

  /// Runs one decision on [entry] (whose `pk` is the `approval_id`); true once
  /// it went through. The caller reloads the request: a decision can finish the
  /// whole chain and change the request's status.
  Future<bool> decideApproval(
    SignatoryDetailModel entry,
    EmployeeLeaveApprovalAction action,
    String comments,
  ) async {
    try {
      final message = await _repository.decideApproval(
        approvalId: entry.pk,
        action: action,
        comments: comments,
      );
      CustomToast.showToast(
        message ??
            switch (action) {
              EmployeeLeaveApprovalAction.approve => 'Leave request approved',
              EmployeeLeaveApprovalAction.reject => 'Leave request rejected',
              EmployeeLeaveApprovalAction.overrideApprove =>
                'Leave request override approved',
              EmployeeLeaveApprovalAction.overrideReject =>
                'Leave request override rejected',
            },
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the leave approval',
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

  DataUiStatus _downloadStatus = DataUiStatus.initial;
  DataUiStatus get downloadStatus => _downloadStatus;

  Future<DownloadResult?> downloadPdf(int id) async {
    _downloadStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.downloadLeaveRequestPdf(id);
      _downloadStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Leave request PDF downloaded successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to download leave request PDF',
        type: ToastType.error,
      );
      notifyListeners();
      return null;
    } catch (_) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      notifyListeners();
      return null;
    }
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<EmployeeLeaveHistoryByIdData>? _historyById;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;

  AuditHistoryByIdResponse<EmployeeLeaveHistoryByIdData>? get historyById =>
      _historyById;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            _historyByIdStatus == DataUiStatus.loaded)) {
      return;
    }
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasCancelPermission = false;
    _hasAuditViewPermission = false;
    _hasExportPermission = false;
    _hasApprovePermission = false;
    _hasRejectPermission = false;
    _hasOverridePermission = false;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _requestPreview = null;
    _previewStatus = DataUiStatus.initial;

    _downloadStatus = DataUiStatus.initial;

    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;

    notifyListeners();
  }
}
