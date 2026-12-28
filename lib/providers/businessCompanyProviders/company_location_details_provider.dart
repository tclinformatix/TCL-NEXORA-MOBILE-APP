import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_location_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_location_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/geo_data.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One company location's details page: record, update, delete and history.
/// Separate from the list provider so opening a page never changes what the
/// list is filtered to.
class CompanyLocationDetailsProvider extends SafeChangeNotifier {
  final CompanyLocationRepository _repository;
  final GeoData _geo;

  CompanyLocationDetailsProvider({
    required CompanyLocationRepository repository,
    GeoData? geo,
  }) : _repository = repository,
       _geo = geo ?? GeoData.instance;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.companyLocation, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Countries (for "City, Country") ───────────────────────────────────────

  /// Best effort: the page shows the stored ISO code until the offline country
  /// list has loaded, and keeps showing it if it never does.
  Future<void> loadCountries() async {
    if (_geo.isLoaded) return;
    try {
      await _geo.countries();
      notifyListeners();
    } catch (_) {
      // Keep the code.
    }
  }

  String countryName(String code) => _geo.countryName(code);

  /// The country / city source, handed to the form so it reads the same one.
  GeoData get geo => _geo;

  // ── Form options ──────────────────────────────────────────────────────────

  List<CompanyLocationCompany> _companies = const [];
  List<CompanyLocationChoice> _locationTypes = const [];

  List<CompanyLocationCompany> get companies => _companies;
  List<CompanyLocationChoice> get locationTypes => _locationTypes;

  /// The edit form's company and location type options. Best effort: the form
  /// still opens without them (it keeps the record's own company and type), so
  /// a failure here costs only the choice of another one.
  Future<void> fetchOptions() async {
    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _locationTypes = utils.locationTypes;
      notifyListeners();
    } catch (_) {
      // Keep whatever was loaded before.
    }
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  CompanyLocationDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  CompanyLocationDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load company location';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  Future<bool> updateLocation(int id, CompanyLocationFormData data) async {
    bool success = false;
    try {
      await _repository.updateLocation(id, data);
      CustomToast.showToast(
        'Company location updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update company location',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  /// A refused delete (the location is still referenced) answers 400 with the
  /// reason, which is toasted; the page stays.
  Future<bool> deleteLocation(int id) async {
    try {
      await _repository.deleteLocation(id);
      CustomToast.showToast(
        'Company location deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete company location',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<CompanyLocationHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<CompanyLocationHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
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
      _historyError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Called when the page opens, so a previous record never shows while the new
  /// one loads.
  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _detailsStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _detailsError = null;
    _historyError = null;
    _details = null;
    _historyById = null;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    notifyListeners();
  }
}
