import 'package:flutter/foundation.dart';

import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';

/// The per-record audit history (`{id}/history/`, `audit-view`) both the list
/// provider (a card's "View History") and the details provider (a FAB action)
/// need. One status + error + payload, refetched on every open.
mixin EmergencyAdvanceHistoryMixin on ChangeNotifier {
  EmergencyAdvancePayoutRepository get historyRepository;

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await historyRepository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          error.message ?? 'Failed to load emergency advance history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Forgets the loaded history. The owning provider's reset calls this before
  /// it notifies.
  @protected
  void resetHistory() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
  }
}
