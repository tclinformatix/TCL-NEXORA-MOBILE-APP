import 'package:material_ui/material_ui.dart';

import '../../models/payroll/bank_advice_models.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'bank_advice_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// One salary advice letter: what the bank was told to pay, and to whom.
///
/// Route-scoped — the details screen creates one per visit — so nothing a
/// previous letter left behind can show through while this one loads.
///
/// The schedule is read-only on purpose. Its figures come from payroll, and a
/// letter whose amounts could be typed over would stop being evidence of what
/// payroll calculated. To change who is on it, delete the draft and raise it
/// again.
class BankAdviceDetailsProvider extends SafeChangeNotifier {
  final BankAdviceRepository _repository;
  final int adviceId;

  BankAdviceDetailsProvider({
    required BankAdviceRepository repository,
    required this.adviceId,
    BankAdvicePermissions? permissions,
  }) : _repository = repository,
       _permissions = permissions ?? BankAdvicePermissions();

  // ── Permissions ───────────────────────────────────────────────────────────

  final BankAdvicePermissions _permissions;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _permissions.view;
  bool get hasUpdatePermission => _permissions.update;
  bool get hasDeletePermission => _permissions.delete;

  /// Whether the run's Payroll Disbursement page may be opened from here.
  bool get canOpenDisbursement => _permissions.disbursement;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _permissions.check(context, forceRefresh: forceRefresh);
    } catch (_) {
      _permissions
        ..view = false
        ..update = false
        ..delete = false
        ..disbursement = false;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── The letter ────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  BankAdviceModel? _advice;
  bool _acting = false;

  DataUiStatus get status => _status;
  String? get error => _error;
  BankAdviceModel? get advice => _advice;

  /// True while issue / cancel / delete is in flight.
  bool get acting => _acting;

  /// Only a draft has not yet been handed to the bank.
  bool get canIssue => hasUpdatePermission && (_advice?.isDraft ?? false);

  /// A letter can be withdrawn until it has been paid against.
  bool get canCancel =>
      hasUpdatePermission &&
      _advice != null &&
      !_advice!.isCancelled &&
      !_advice!.isDisbursed;

  /// An issued letter cannot be deleted — the bank holds a copy. Cancelling it
  /// keeps the record and the reference number.
  bool get canDelete => hasDeletePermission && (_advice?.isDraft ?? false);

  Future<void> fetch({bool silent = false}) async {
    if (!silent) {
      _status = DataUiStatus.loading;
      _error = null;
      notifyListeners();
    }
    try {
      _advice = await _repository.fetchAdvice(adviceId);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the bank advice';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    notifyListeners();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Marks the letter as handed to the bank, freezing its figures. The server
  /// answers with what the bank cannot credit — the one moment somebody can
  /// still fix it, before the letter leaves the office.
  Future<bool> issue() async {
    return _act(() async {
      final result = await _repository.issue(adviceId);
      CustomToast.showToast(
        'Advice marked as issued.',
        type: ToastType.success,
      );
      for (final warning in result.warnings) {
        CustomToast.showToast(warning, type: ToastType.warning);
      }
    }, failure: 'Failed to issue the bank advice');
  }

  /// The reference number stays used, so the register still shows what
  /// happened. Raise a new advice to replace it.
  Future<bool> cancel() async {
    return _act(() async {
      await _repository.cancel(adviceId);
      CustomToast.showToast('Advice cancelled.', type: ToastType.success);
    }, failure: 'Failed to cancel the bank advice');
  }

  /// Deletes a draft. The page is gone afterwards, so there is nothing to
  /// re-read.
  Future<bool> delete() async {
    if (_acting) return false;
    _acting = true;
    notifyListeners();

    var ok = false;
    try {
      final message = await _repository.deleteAdvice(adviceId);
      CustomToast.showToast(
        message ?? 'Bank advice deleted.',
        type: ToastType.success,
      );
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the bank advice',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _acting = false;
    notifyListeners();
    return ok;
  }

  /// Runs [action], then re-reads the letter so the page shows what the server
  /// holds rather than what it assumes happened.
  Future<bool> _act(
    Future<void> Function() action, {
    required String failure,
  }) async {
    if (_acting) return false;
    _acting = true;
    notifyListeners();

    var ok = false;
    try {
      await action();
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _acting = false;
    await fetch(silent: true);
    return ok;
  }

  /// Opens the letter as a PDF, regenerated from the stored rows.
  Future<void> openLetter() async {
    final advice = _advice;
    if (advice == null) return;
    try {
      await _repository.openLetter(
        advice.id,
        fileName: 'Bank Advice ${advice.referenceNo}.pdf',
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not open the letter.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Could not open the letter.',
        type: ToastType.error,
      );
    }
  }
}
