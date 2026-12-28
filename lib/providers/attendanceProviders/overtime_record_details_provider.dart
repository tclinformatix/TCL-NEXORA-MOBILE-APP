import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/overtime_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/overtime_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class OvertimeRecordDetailsProvider extends SafeChangeNotifier {
  final OvertimeRepository _repository;

  OvertimeRecordDetailsProvider({required OvertimeRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  DataUiStatus get permissionStatus => _permissionStatus;

  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasApprovePermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  // Approve and Reject both depend on the same 'approve' permission per the API doc.
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasApprovePermission;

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
          PermissionFeature.overtimeRecord,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.approve,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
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
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.approve:
          _hasApprovePermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  OvertimeRecordDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  OvertimeRecordDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchOvertimeRecordDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load overtime record details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<bool> updateRecord(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateOvertimeRecord(id, data);
      CustomToast.showToast(
        'Overtime record updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update overtime record',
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

  Future<bool> deleteRecord(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteOvertimeRecord(id);
      CustomToast.showToast(
        message ?? 'Overtime record deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete overtime record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return success;
  }

  Future<bool> approveOrReject(
    int id, {
    required String status,
    String? remarks,
  }) async {
    bool success = false;
    try {
      await _repository.approveOrRejectOvertimeRecord(
        id,
        status: status,
        remarks: remarks,
      );
      CustomToast.showToast(
        status == 'APPROVED'
            ? 'Overtime record approved successfully'
            : 'Overtime record rejected successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update overtime record status',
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

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<OvertimeRecordHistoryByIdData>? _historyById;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;

  AuditHistoryByIdResponse<OvertimeRecordHistoryByIdData>? get historyById =>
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
      final result = await _repository.fetchOvertimeRecordHistoryById(id);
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
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasApprovePermission = false;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;

    notifyListeners();
  }
}
