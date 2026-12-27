import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/loan/loan_settlement_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/loanRepositories/loan_settlement_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/error_message.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// State of one settlement's page, scoped to its route. [own] is the employee
/// reading their own request, who may also change it; otherwise it is an
/// approver, who reads it and decides on it.
class LoanSettlementDetailsProvider extends ChangeNotifier {
  LoanSettlementDetailsProvider({
    required LoanSettlementRepository repository,
    required this.id,
    required this.own,
  }) : _repository = repository;

  final LoanSettlementRepository _repository;
  final int id;
  final bool own;

  // An upload can finish after the page has closed.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  String get feature =>
      own ? PermissionFeature.myLoans : PermissionFeature.loanRepayments;

  DataUiStatus permissionStatus = DataUiStatus.initial;
  final Set<String> _allowed = {};

  bool get canView => _allowed.contains(PermissionAction.view);
  bool _mine(String action) => own && _allowed.contains(action);
  bool get mayUpdate => _mine(PermissionAction.update);
  bool get mayDelete => _mine(PermissionAction.delete);

  /// Adding proof goes with raising a request as much as with changing one.
  bool get mayAddProof => _mine(PermissionAction.create) || mayUpdate;

  /// Submitting and taking a submitted request back.
  bool get maySubmit => _mine(PermissionAction.submit);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  LoanSettlementDetails? details;

  /// A change is being saved.
  bool busy = false;

  Future<void> checkPermissions(BuildContext context) async {
    permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          if (own) ...[
            PermissionAction.create,
            PermissionAction.update,
            PermissionAction.delete,
            PermissionAction.submit,
          ],
        ])
          PermissionCheckRequest(feature, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: true,
    );
    _allowed
      ..clear()
      ..addAll([
        for (final result in results)
          if (result.allowed) result.action,
      ]);
    permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  /// A settlement already on screen stays there while it is read again.
  Future<void> fetch() async {
    if (details == null) status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      details = await _repository.fetchDetails(id, own: own);
      status = DataUiStatus.loaded;
    } catch (e) {
      final reason = describeError(
        e,
        fallback: 'Failed to load the settlement',
      );
      if (details == null) {
        error = reason;
        status = DataUiStatus.error;
      } else {
        CustomToast.showToast(reason, type: ToastType.error);
      }
    }
    notifyListeners();
  }

  Future<bool> update(Map<String, dynamic> data) => _change(
    () => _repository.update(id, data),
    done: 'Settlement updated',
    failed: 'Failed to update the settlement',
  );

  Future<bool> submit() => _change(
    () => _repository.submit(id),
    done: 'Settlement submitted for approval',
    failed: 'Failed to submit the settlement',
  );

  Future<bool> cancel() => _change(
    () => _repository.cancel(id),
    done: 'Settlement cancelled',
    failed: 'Failed to cancel the settlement',
  );

  Future<bool> delete() => _change(
    () => _repository.delete(id),
    done: 'Settlement deleted',
    failed: 'Failed to delete the settlement',
    reload: false,
  );

  Future<bool> addProof(List<PlatformFile> files) => _change(
    () => _repository.addAttachments(id, files),
    done: 'Proof of payment added',
    failed: 'Failed to upload the proof of payment',
  );

  Future<bool> removeProof(int attachmentId) => _change(
    () => _repository.deleteAttachment(id, attachmentId),
    done: 'File removed',
    failed: 'Failed to remove the file',
  );

  Future<void> openProof(LoanSettlementAttachment attachment) async {
    try {
      await _repository.openAttachment(id, attachment, own: own);
    } catch (_) {
      CustomToast.showToast(
        'Could not open ${attachment.fileName}',
        type: ToastType.error,
      );
    }
  }

  /// One change at a time; what the page shows afterwards is always the
  /// server's answer, never a guess.
  Future<bool> _change(
    Future<void> Function() action, {
    required String done,
    required String failed,
    bool reload = true,
  }) async {
    if (busy) return false;
    busy = true;
    notifyListeners();
    var ok = false;
    try {
      await action();
      ok = true;
      CustomToast.showToast(done, type: ToastType.success);
    } catch (e) {
      CustomToast.showToast(
        describeError(e, fallback: failed),
        type: ToastType.error,
      );
    }
    if (ok && reload) await fetch();
    busy = false;
    notifyListeners();
    return ok;
  }
}
