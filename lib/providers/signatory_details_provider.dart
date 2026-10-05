import 'package:cupertino_ui/cupertino_ui.dart';

import '../models/audit_history_models.dart';
import '../repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import '../services/api_service.dart';
import '../utils/api_exception.dart';
import '../utils/common_primitives.dart';
import '../widgets/general/show_toast_message.dart';

class SignatoryDetailsProvider extends ChangeNotifier {
  final ErpSignatoryApprovalsRepository _repository;

  SignatoryDetailsProvider({
    required ErpSignatoryApprovalsRepository repository,
  }) : _repository = repository;

  DataUiStatus _signatoryActionStatus = DataUiStatus.initial;
  String? _signatoryActionError;

  DataUiStatus get signatoryActionStatus => _signatoryActionStatus;
  String? get signatoryActionError => _signatoryActionError;

  DataUiStatus _signatoryEntryAuditHistoryStatus = DataUiStatus.initial;
  String? _signatoryEntryAuditHistoryError;

  AuditHistoryByIdResponse? _signatoryEntryAuditHistoryById;
  AuditHistoryByIdResponse? get signatoryEntryAuditHistoryById =>
      _signatoryEntryAuditHistoryById;

  DataUiStatus get signatoryEntryAuditHistoryStatus =>
      _signatoryEntryAuditHistoryStatus;
  String? get signatoryEntryAuditHistoryError =>
      _signatoryEntryAuditHistoryError;

  final Map<String, String> _taskContentTypesCache = {};

  Future<bool> signatoryApprove(
    String signatoryLayerId,
    String comments, {
    BackendSource? backend,
  }) async {
    _signatoryActionStatus = DataUiStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _repository.approve(
        signatoryLayerId,
        comments,
        backendOverride: backend,
      );
      _signatoryActionStatus = DataUiStatus.loaded;
      CustomToast.showToast('Signatory approved', type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
    return false;
  }

  Future<bool> signatoryReject(
    String signatoryLayerId,
    String comments, {
    BackendSource? backend,
  }) async {
    _signatoryActionStatus = DataUiStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _repository.reject(
        signatoryLayerId,
        comments,
        backendOverride: backend,
      );
      _signatoryActionStatus = DataUiStatus.loaded;
      CustomToast.showToast('Signatory rejected', type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
    return false;
  }

  Future<bool> signatoryOverrideApprove(
    String taskType,
    String taskObjectId,
    String comments, {
    BackendSource? backend,
  }) async {
    _signatoryActionStatus = DataUiStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      if (_taskContentTypesCache[taskType] == null) {
        final taskContentTypes = await _repository.getTaskContentTypes(
          modelName: taskType,
          backendOverride: backend,
        );
        if (taskContentTypes.isEmpty) {
          throw ApiException(message: 'No task content types found');
        }
        _taskContentTypesCache[taskType] = taskContentTypes.first.id;
      }
      await _repository.overrideApprove(
        _taskContentTypesCache[taskType]!,
        taskObjectId,
        comments,
        backendOverride: backend,
      );
      _signatoryActionStatus = DataUiStatus.loaded;
      CustomToast.showToast('Signatory approved', type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
    return false;
  }

  Future<bool> signatoryOverrideReject(
    String taskType,
    String taskObjectId,
    String comments, {
    BackendSource? backend,
  }) async {
    _signatoryActionStatus = DataUiStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      if (_taskContentTypesCache[taskType] == null) {
        final taskContentTypes = await _repository.getTaskContentTypes(
          modelName: taskType,
          backendOverride: backend,
        );
        if (taskContentTypes.isEmpty) {
          throw ApiException(message: 'No task content types found');
        }
        _taskContentTypesCache[taskType] = taskContentTypes.first.id;
      }
      await _repository.overrideReject(
        _taskContentTypesCache[taskType]!,
        taskObjectId,
        comments,
        backendOverride: backend,
      );
      _signatoryActionStatus = DataUiStatus.loaded;
      CustomToast.showToast('Signatory rejected', type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = DataUiStatus.error;
      _signatoryActionError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
    return false;
  }

  Future<void> fetchSignatoryEntryHistoryById({
    required String signatoryLayerEntryPk,
    BackendSource? backend,
  }) async {
    _signatoryEntryAuditHistoryStatus = DataUiStatus.loading;
    _signatoryEntryAuditHistoryError = null;
    _signatoryEntryAuditHistoryById = null;

    notifyListeners();

    try {
      _signatoryEntryAuditHistoryById = await _repository
          .getApprovalHistoryById(
            signatoryLayerEntryPk,
            backendOverride: backend,
          );
      _signatoryEntryAuditHistoryStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _signatoryEntryAuditHistoryStatus = DataUiStatus.error;
      _signatoryEntryAuditHistoryError =
          e.message ?? 'Failed to fetch signatory entry history';
      CustomToast.showToast(
        _signatoryEntryAuditHistoryError!,
        type: ToastType.error,
      );
      notifyListeners();
    } catch (e) {
      _signatoryEntryAuditHistoryStatus = DataUiStatus.error;
      _signatoryEntryAuditHistoryError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(
        _signatoryEntryAuditHistoryError!,
        type: ToastType.error,
      );
      notifyListeners();
    }
  }

  void resetSignatoryDetailsStateAndData() {
    _signatoryActionStatus = DataUiStatus.initial;
    _signatoryActionError = null;
    _signatoryEntryAuditHistoryStatus = DataUiStatus.initial;
    _signatoryEntryAuditHistoryError = null;
    _signatoryEntryAuditHistoryById = null;
    notifyListeners();
  }
}
