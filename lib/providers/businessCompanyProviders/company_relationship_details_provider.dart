import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_relationship_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_relationship_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One company relationship's details page: record, the corporate network around
/// both companies, update, delete and history. Separate from the list provider
/// so opening a page never changes what the list is filtered to.
class CompanyRelationshipDetailsProvider extends SafeChangeNotifier {
  final CompanyRelationshipRepository _repository;

  CompanyRelationshipDetailsProvider({
    required CompanyRelationshipRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasCompanyViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  /// Whether the user may open a company's own page, which decides if the two
  /// companies are links.
  bool get hasCompanyViewPermission => _hasCompanyViewPermission;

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
          PermissionCheckRequest(PermissionFeature.companyRelationship, action),
        PermissionCheckRequest(
          PermissionFeature.company,
          PermissionAction.view,
        ),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      final isCompany = result.feature == PermissionFeature.company;
      switch (result.action) {
        case PermissionAction.view:
          if (isCompany) {
            _hasCompanyViewPermission = result.allowed;
          } else {
            _hasViewPermission = result.allowed;
          }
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

  // ── Form options ──────────────────────────────────────────────────────────

  List<CompanyRelationshipCompany> _companies = const [];
  List<CompanyRelationshipChoice> _relationshipTypes = const [];

  List<CompanyRelationshipCompany> get companies => _companies;
  List<CompanyRelationshipChoice> get relationshipTypes => _relationshipTypes;

  /// The edit form's relationship type options. Best effort: the form still
  /// opens without them (it keeps the record's own type), so a failure here
  /// costs only the choice of another one.
  Future<void> fetchOptions() async {
    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _relationshipTypes = utils.relationshipTypes;
      notifyListeners();
    } catch (_) {
      // Keep whatever was loaded before.
    }
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  CompanyRelationshipDetailModel? _details;

  /// Bumped per fetch (and on reset): a slow answer for a record the user has
  /// left, or for an earlier request, never overwrites a newer one.
  int _detailsToken = 0;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  CompanyRelationshipDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    final token = ++_detailsToken;
    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    CompanyRelationshipDetailModel? record;
    try {
      record = await _repository.fetchDetails(id);
      if (token != _detailsToken) return;
      _details = record;
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _detailsToken) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load company relationship';
    } catch (_) {
      if (token != _detailsToken) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    }
    notifyListeners();

    // The record is on screen; the network around its two companies follows.
    if (record != null) await _fetchNetwork(record, token);
  }

  // ── Corporate network ─────────────────────────────────────────────────────

  DataUiStatus _networkStatus = DataUiStatus.initial;
  CompanyHierarchy? _fromHierarchy;
  CompanyHierarchy? _toHierarchy;

  /// `loading` while the two hierarchies are being fetched, `loaded` afterwards
  /// (each of them may still be `null`: the section is secondary, so a failed
  /// hierarchy only says "unavailable").
  DataUiStatus get networkStatus => _networkStatus;
  CompanyHierarchy? get fromHierarchy => _fromHierarchy;
  CompanyHierarchy? get toHierarchy => _toHierarchy;

  Future<CompanyHierarchy?> _hierarchyOf(int companyId) async {
    try {
      return await _repository.fetchHierarchy(companyId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _fetchNetwork(
    CompanyRelationshipDetailModel record,
    int token,
  ) async {
    _networkStatus = DataUiStatus.loading;
    _fromHierarchy = null;
    _toHierarchy = null;
    notifyListeners();

    final results = await Future.wait([
      _hierarchyOf(record.fromCompanyId),
      _hierarchyOf(record.toCompanyId),
    ]);
    if (token != _detailsToken) return;
    _fromHierarchy = results[0];
    _toHierarchy = results[1];
    _networkStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  Future<bool> updateRelationship(
    int id,
    CompanyRelationshipFormData data,
  ) async {
    bool success = false;
    try {
      await _repository.updateRelationship(id, data);
      CustomToast.showToast(
        'Company relationship updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update company relationship',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> deleteRelationship(int id) async {
    try {
      await _repository.deleteRelationship(id);
      CustomToast.showToast(
        'Company relationship deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete company relationship',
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
  AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>?
  get historyById => _historyById;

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
    _detailsToken++;

    _permissionStatus = DataUiStatus.initial;
    _detailsStatus = DataUiStatus.initial;
    _networkStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _detailsError = null;
    _historyError = null;
    _details = null;
    _fromHierarchy = null;
    _toHierarchy = null;
    _historyById = null;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasCompanyViewPermission = false;
    notifyListeners();
  }
}
