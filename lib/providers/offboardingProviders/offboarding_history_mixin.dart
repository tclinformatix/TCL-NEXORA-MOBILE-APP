import 'package:flutter/foundation.dart';

import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'offboarding_messages.dart';

/// A record's audit trail (`{pk}/history/`): its status, error and payload, and
/// the fetch that fills them. A provider names the call in
/// [requestHistoryById]; the screen hands the rest to `AuditHistoryByIdModal`.
mixin OffboardingHistoryMixin on ChangeNotifier {
  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<OffboardingHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<OffboardingHistoryByIdData>? get historyById =>
      _historyById;

  @protected
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>>
  requestHistoryById(int id);

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await requestHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = offboardingNetworkError;
    }
    notifyListeners();
  }

  /// Forgets the loaded history. The caller notifies.
  void resetHistory() {
    _historyById = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
  }
}
