import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart'
    show PayrollPageInfo;
import '../../models/payroll/payroll_record_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/payroll_record_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/error_message.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One server-paged, server-searched list. An answer that a newer request has
/// overtaken, or that arrives after the page closed, is dropped.
abstract class _PagedProvider extends SafeChangeNotifier {
  DataUiStatus status = DataUiStatus.initial;
  String? error;
  String searchQuery = '';
  PayrollPageInfo page = const PayrollPageInfo();
  int _request = 0;
  bool _disposed = false;

  /// Loads page [number] into the subclass and returns its position.
  @protected
  Future<PayrollPageInfo> load(int number);

  Future<void> fetch({int number = 1}) async {
    final request = ++_request;
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      final info = await load(number);
      if (_stale(request)) return;
      page = info;
      status = info.count == 0 ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (_stale(request)) return;
      error = describeError(e);
      status = DataUiStatus.error;
    }
    notifyListeners();
  }

  bool _stale(int request) => _disposed || request != _request;

  Future<void> goToPage(int number) => fetch(number: number);

  Future<void> changePageSize(int size) {
    page = PayrollPageInfo(pageSize: size);
    return fetch();
  }

  Future<void> search(String value) {
    searchQuery = value.trim();
    return fetch();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The runs the Payroll Records page starts from.
class PayrollRecordsProvider extends _PagedProvider {
  final PayrollRecordRepository _repository;

  PayrollRecordsProvider({required PayrollRecordRepository repository})
    : _repository = repository;

  DataUiStatus permissionStatus = DataUiStatus.initial;
  bool hasViewPermission = false;
  List<PayrollRunListItem> runs = const [];

  void reset() {
    _request++;
    permissionStatus = status = DataUiStatus.initial;
    hasViewPermission = false;
    error = null;
    searchQuery = '';
    page = const PayrollPageInfo();
    runs = const [];
    notifyListeners();
  }

  Future<void> checkPermissions({required BuildContext context}) async {
    permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.payrollRecordManagement,
          PermissionAction.view,
        ),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: true,
    );
    hasViewPermission = results.any((r) => r.allowed);
    permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  @override
  Future<PayrollPageInfo> load(int number) async {
    final answer = await _repository.fetchRuns(
      page: number,
      pageSize: page.pageSize,
      search: searchQuery,
    );
    runs = answer.runs;
    return answer.page;
  }
}

/// One run's records.
class PayrollRunRecordListProvider extends _PagedProvider {
  final PayrollRecordRepository _repository;
  final int runId;

  PayrollRunRecordListProvider({
    required PayrollRecordRepository repository,
    required this.runId,
  }) : _repository = repository;

  PayrollRecordPage answer = const PayrollRecordPage();

  @override
  Future<PayrollPageInfo> load(int number) async {
    answer = await _repository.fetchRecords(
      runId,
      page: number,
      pageSize: page.pageSize,
      search: searchQuery,
    );
    return answer.page;
  }
}
