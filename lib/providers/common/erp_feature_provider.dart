import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/common/erp_api_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';
import '../../models/common/erp_utils_models.dart';

const _networkError =
    'Network error. Please check your connection and try again.';

/// The server's words for [error], else [fallback].
String erpErrorText(Object error, String fallback) =>
    error is ApiException ? error.message ?? fallback : _networkError;

/// What every asset page shares: its permissions, and saving with a toast
/// either way. Each is owned by its screen.
abstract class ErpFeatureProvider extends SafeChangeNotifier {
  final ErpApiRepository repository;

  ErpFeatureProvider(this.repository);

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// A reply can land after the page has gone.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  Set<String> _allowed = const {};

  DataUiStatus get permissionStatus => _permissionStatus;

  /// Everything the page may ask [can] about.
  List<PermissionCheckRequest> get permissionRequests;

  bool can(String feature, String action) =>
      _allowed.contains('$feature:$action');

  Future<void> checkPermissions(BuildContext context) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    ownCompanyReference = context
        .read<AuthProvider>()
        .currentUser
        ?.companyId
        ?.toString();
    final results = await permissions.bulkCheckPermissions(
      requests: permissionRequests,
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: true,
    );
    _allowed = {
      for (final result in results)
        if (result.allowed) '${result.feature}:${result.action}',
    };
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  /// The HRM id of the user's company, which picks the default company.
  String? ownCompanyReference;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  /// Runs one write. Returns whether it worked, having said so either way;
  /// a null [done] leaves the success to the caller, which has more to say.
  Future<bool> save(
    Future<void> Function() write, {
    required String? done,
    required String failed,
  }) async {
    if (_isSaving) return false;
    _isSaving = true;
    notifyListeners();
    try {
      await write();
      if (done != null) CustomToast.showToast(done, type: ToastType.success);
      return true;
    } catch (e) {
      CustomToast.showToast(erpErrorText(e, failed), type: ToastType.error);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}

/// An asset page scoped to one of the user's companies.
abstract class ErpCompanyProvider extends ErpFeatureProvider {
  ErpCompanyProvider(super.repository);

  /// The utils endpoint this page's permission opens.
  String get utilsEndpoint;

  DataUiStatus utilsStatus = DataUiStatus.initial;
  String? utilsError;
  ErpStatic choices = const ErpStatic();
  String? companyId;

  UtilsCompanyModel? get company =>
      choices.companies.where((c) => c.id == companyId).firstOrNull;

  /// The choices and companies, then whatever [loadCompanyOptions] needs. A
  /// [companyId] already set (brought back by navigation) is kept when the
  /// user still has it.
  Future<void> loadUtils() async {
    utilsStatus = DataUiStatus.loading;
    utilsError = null;
    notifyListeners();
    try {
      choices = await repository.fetchStatic(utilsEndpoint);
      final companies = choices.companies;
      if (company == null) {
        companyId =
            (companies
                        .where((c) => c.referenceId == ownCompanyReference)
                        .firstOrNull ??
                    companies.firstOrNull)
                ?.id;
      }
      if (companyId == null) {
        utilsStatus = DataUiStatus.error;
        utilsError = 'No company is available to you.';
      } else {
        await loadCompanyOptions();
        utilsStatus = DataUiStatus.loaded;
      }
    } catch (e) {
      utilsStatus = DataUiStatus.error;
      utilsError = erpErrorText(e, 'Failed to load the filters');
    }
    notifyListeners();
  }

  Future<void> loadCompanyOptions() async {}
}
