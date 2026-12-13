import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/loan/loan_repayment_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/loanRepositories/loan_repayment_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/error_message.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Loan Repayments page. The server sends the whole ledger, so
/// the search runs here.
class LoanRepaymentsProvider extends SafeChangeNotifier {
  final LoanRepaymentRepository _repository;

  LoanRepaymentsProvider({required LoanRepaymentRepository repository})
    : _repository = repository;

  DataUiStatus permissionStatus = DataUiStatus.initial;
  bool hasViewPermission = false;

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  String searchQuery = '';
  List<LoanRepayment> _all = const [];

  List<LoanRepayment> get repayments => [
    for (final r in _all)
      if (r.matches(searchQuery)) r,
  ];

  bool get isEmptyLedger => _all.isEmpty;

  /// Across the rows on show.
  double get totalPaid =>
      repayments.fold(0, (sum, repayment) => sum + repayment.amountPaid);

  void reset() {
    permissionStatus = status = DataUiStatus.initial;
    hasViewPermission = false;
    error = null;
    searchQuery = '';
    _all = const [];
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

  Future<void> fetch() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      _all = await _repository.fetchAll();
      status = DataUiStatus.loaded;
    } catch (e) {
      _all = const [];
      error = describeError(e, fallback: 'Failed to load the loan repayments');
      status = DataUiStatus.error;
    }
    notifyListeners();
  }

  void search(String value) {
    searchQuery = value;
    notifyListeners();
  }
}
