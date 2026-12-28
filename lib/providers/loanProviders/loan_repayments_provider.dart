import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/loan/loan_repayment_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/loanRepositories/loan_repayment_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../common/paged_list.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Loan Repayments page. The server pages and searches the
/// ledger, and adds up what the search matches.
class LoanRepaymentsProvider extends SafeChangeNotifier {
  final LoanRepaymentRepository _repository;

  LoanRepaymentsProvider({required LoanRepaymentRepository repository})
    : _repository = repository;

  DataUiStatus permissionStatus = DataUiStatus.initial;
  bool hasViewPermission = false;

  String searchQuery = '';

  late final PagedList<LoanRepayment> list = PagedList(
    fetch: (page, pageSize, cancel) => _repository.fetchPage(
      page: page,
      pageSize: pageSize,
      search: searchQuery,
      cancelToken: cancel,
    ),
    idOf: (repayment) => repayment.id,
    notify: notifyListeners,
    failure: 'Failed to load the loan repayments',
  );

  /// What every matching repayment adds up to, loaded here or not. Null until
  /// it is known, or when the server could not say: the list still stands.
  double? total;
  int _totalToken = 0;

  void reset() {
    permissionStatus = DataUiStatus.initial;
    hasViewPermission = false;
    searchQuery = '';
    total = null;
    _totalToken++;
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
          PermissionFeature.loanRepayments,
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

  Future<void> fetch() => Future.wait([list.refresh(), _fetchTotal()]);

  Future<void> _fetchTotal() async {
    final token = ++_totalToken;
    total = null;
    double? answer;
    try {
      answer = await _repository.fetchTotal(search: searchQuery);
    } catch (_) {
      return;
    }
    // Only the answer for the search in force counts.
    if (token != _totalToken) return;
    total = answer;
    notifyListeners();
  }

  void search(String value) {
    searchQuery = value.trim();
    fetch();
  }
}
