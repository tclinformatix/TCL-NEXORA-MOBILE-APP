import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_record_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/payroll_record_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../common/paged_list.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The runs the Payroll Records page starts from.
class PayrollRecordsProvider extends SafeChangeNotifier {
  final PayrollRecordRepository _repository;

  PayrollRecordsProvider({required PayrollRecordRepository repository})
    : _repository = repository;

  DataUiStatus permissionStatus = DataUiStatus.initial;
  bool hasViewPermission = false;

  late final list = PagedList<PayrollRunListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load the payroll runs',
  );
  String searchQuery = '';

  List<PayrollRunListItem> get runs => list.items;

  Future<void> fetch({bool silent = false}) => list.refresh(silent: silent);

  Future<void> search(String value) {
    searchQuery = value.trim();
    return fetch();
  }

  void reset() {
    permissionStatus = DataUiStatus.initial;
    hasViewPermission = false;
    searchQuery = '';
    list.reset();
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

  Future<PageResult<PayrollRunListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final answer = await _repository.fetchRuns(
      page: page,
      pageSize: pageSize,
      search: searchQuery,
      cancelToken: cancel,
    );
    return (
      items: answer.runs,
      count: answer.page.count,
      totalPages: answer.page.totalPages,
    );
  }
}

/// One run's records.
class PayrollRunRecordListProvider extends SafeChangeNotifier {
  final PayrollRecordRepository _repository;
  final int runId;

  PayrollRunRecordListProvider({
    required PayrollRecordRepository repository,
    required this.runId,
  }) : _repository = repository;

  late final list = PagedList<PayrollRecordRow>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load the payroll records',
  );
  String searchQuery = '';

  /// The last answer, for its totals: they cover everything the search matches,
  /// not only the rows loaded so far.
  PayrollRecordPage totals = const PayrollRecordPage();

  List<PayrollRecordRow> get records => list.items;

  Future<void> fetch({bool silent = false}) => list.refresh(silent: silent);

  Future<void> search(String value) {
    searchQuery = value.trim();
    return fetch();
  }

  Future<PageResult<PayrollRecordRow>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final answer = await _repository.fetchRecords(
      runId,
      page: page,
      pageSize: pageSize,
      search: searchQuery,
      cancelToken: cancel,
    );
    if (!cancel.isCancelled) totals = answer;
    return (
      items: answer.records,
      count: answer.page.count,
      totalPages: answer.page.totalPages,
    );
  }

  /// Stops whatever is still being read: the page closed.
  @override
  void dispose() {
    list.reset();
    super.dispose();
  }
}
