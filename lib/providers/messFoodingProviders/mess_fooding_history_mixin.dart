import 'package:flutter/foundation.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'mess_fooding_messages.dart';

/// A record's audit trail (`{pk}/history/`): its status, error and payload, and
/// the fetch that fills them. A provider names the call in
/// [requestHistoryById]; the screen hands the rest to `AuditHistoryByIdModal`.
mixin MessFoodingHistoryMixin on ChangeNotifier {
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<MessFoodingHistoryByIdData>? _historyById;

  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;
  AuditHistoryByIdResponse<MessFoodingHistoryByIdData>? get historyById =>
      _historyById;

  @protected
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id);

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyByIdStatus == DataUiStatus.loading) return;

    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await requestHistoryById(id);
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
      _historyByIdError = messFoodingNetworkError;
    }
    notifyListeners();
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
  }
}
