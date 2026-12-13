
import '../models/signatory_details_model.dart';
import '../repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import '../services/api_service.dart';
import '../utils/api_exception.dart';
import '../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Runs one of a signatory's decisions on an entry; true once it went through.
/// The implementation reports its own failures to the user.
typedef SignatoryDecision =
    Future<bool> Function(SignatoryDetailModel entry, String comments);

/// What a signatory's four decisions call.
///
/// The approval section's layout, dialogs and rules about comments are the same
/// for every feature; where a decision *goes* is not. ERP's features are
/// decided on the ERP host, HRM's through HRM's bridge into the same engine, and
/// leave in a chain of its own - one of these per flow keeps the section
/// ignorant of all three.
class SignatoryDecisions {
  final SignatoryDecision approve;
  final SignatoryDecision reject;
  final SignatoryDecision overrideApprove;
  final SignatoryDecision overrideReject;

  const SignatoryDecisions({
    required this.approve,
    required this.reject,
    required this.overrideApprove,
    required this.overrideReject,
  });

  /// An ERP record: decided on the ERP host. An override finds the task by the
  /// model's ERP content type plus the record's id.
  factory SignatoryDecisions.erp(
    SignatoryDetailsProvider provider, {
    required SignatoryTaskType taskType,
    required String taskObjectId,
  }) {
    return SignatoryDecisions(
      approve: (entry, comments) =>
          provider.signatoryApprove(entry.pk.toString(), comments),
      reject: (entry, comments) =>
          provider.signatoryReject(entry.pk.toString(), comments),
      overrideApprove: (entry, comments) => provider.signatoryOverrideApprove(
        taskType.name,
        taskObjectId,
        comments,
      ),
      overrideReject: (entry, comments) => provider.signatoryOverrideReject(
        taskType.name,
        taskObjectId,
        comments,
      ),
    );
  }

  /// An HRM record: decided through HRM's bridge, which relays to ERP as the
  /// signed-in employee. Approve and reject need only the entry; an override
  /// names the task the way HRM's payload does (see [HrmSignatoryDetails]).
  factory SignatoryDecisions.hrm(
    SignatoryDetailsProvider provider, {
    required HrmSignatoryDetails details,
  }) {
    return SignatoryDecisions(
      approve: (entry, comments) => provider.signatoryApprove(
        entry.pk.toString(),
        comments,
        backend: BackendSource.hrm,
      ),
      reject: (entry, comments) => provider.signatoryReject(
        entry.pk.toString(),
        comments,
        backend: BackendSource.hrm,
      ),
      overrideApprove: (entry, comments) => provider.signatoryOverrideApprove(
        details.taskType,
        details.taskObjectId,
        comments,
        backend: BackendSource.hrm,
        taskContentTypeId: details.taskContentTypeId,
      ),
      overrideReject: (entry, comments) => provider.signatoryOverrideReject(
        details.taskType,
        details.taskObjectId,
        comments,
        backend: BackendSource.hrm,
        taskContentTypeId: details.taskContentTypeId,
      ),
    );
  }
}

class SignatoryDetailsProvider extends SafeChangeNotifier {
  final ErpSignatoryApprovalsRepository _repository;

  SignatoryDetailsProvider({
    required ErpSignatoryApprovalsRepository repository,
  }) : _repository = repository;

  /// ERP content-type ids by model name. ERP only: HRM's payload carries its own.
  final Map<String, String> _taskContentTypesCache = {};

  Future<bool> signatoryApprove(
    String approvalPk,
    String comments, {
    BackendSource? backend,
  }) {
    return _decide(
      'Signatory approved',
      () => _repository.approve(approvalPk, comments, backendOverride: backend),
    );
  }

  Future<bool> signatoryReject(
    String approvalPk,
    String comments, {
    BackendSource? backend,
  }) {
    return _decide(
      'Signatory rejected',
      () => _repository.reject(approvalPk, comments, backendOverride: backend),
    );
  }

  /// [taskType] is the ERP model name for ERP records and HRM's workflow key for
  /// HRM records; [taskContentTypeId] is HRM's, from its `signatory_details`.
  Future<bool> signatoryOverrideApprove(
    String taskType,
    String taskObjectId,
    String comments, {
    BackendSource? backend,
    int? taskContentTypeId,
  }) {
    return _decide('Override approved', () async {
      await _repository.overrideApprove(
        await _contentTypeId(taskType, backend, taskContentTypeId),
        taskObjectId,
        comments,
        backendOverride: backend,
        taskType: taskType,
      );
    });
  }

  Future<bool> signatoryOverrideReject(
    String taskType,
    String taskObjectId,
    String comments, {
    BackendSource? backend,
    int? taskContentTypeId,
  }) {
    return _decide('Override rejected', () async {
      await _repository.overrideReject(
        await _contentTypeId(taskType, backend, taskContentTypeId),
        taskObjectId,
        comments,
        backendOverride: backend,
        taskType: taskType,
      );
    });
  }

  /// HRM already names the task's content type; ERP is asked once per model.
  Future<String> _contentTypeId(
    String taskType,
    BackendSource? backend,
    int? taskContentTypeId,
  ) async {
    if (backend == BackendSource.hrm) {
      if (taskContentTypeId == null || taskType.isEmpty) {
        throw ApiException(
          message:
              'This request has no approval task to override yet. Refresh and try again.',
        );
      }
      return taskContentTypeId.toString();
    }

    final cached = _taskContentTypesCache[taskType];
    if (cached != null) return cached;
    final taskContentTypes = await _repository.getTaskContentTypes(
      modelName: taskType,
    );
    if (taskContentTypes.isEmpty) {
      throw ApiException(message: 'No task content types found');
    }
    return _taskContentTypesCache[taskType] = taskContentTypes.first.id;
  }

  Future<bool> _decide(
    String successMessage,
    Future<void> Function() call,
  ) async {
    try {
      await call();
      CustomToast.showToast(successMessage, type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the signatory',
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
}
