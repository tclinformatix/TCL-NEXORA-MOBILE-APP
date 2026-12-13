import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/reports/report_catalogue_models.dart';
import '../../repositories/reportRepositories/report_catalogue_repository.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ReportCatalogueProvider extends SafeChangeNotifier {
  final ReportCatalogueRepository _repository;
  final String permissionFeature;
  final String catalogueEndpoint;
  final BackendSource backend;

  /// Keeps only the reports it accepts, for a page that shows part of a shared
  /// catalogue (Emergency Payouts shows the one emergency report from the
  /// salary advance catalogue). Groups left empty are dropped.
  final bool Function(ReportCatalogueItem report)? reportFilter;

  ReportCatalogueProvider({
    required ReportCatalogueRepository repository,
    required this.permissionFeature,
    required this.catalogueEndpoint,
    required this.backend,
    this.reportFilter,
  }) : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  String? _permissionError;
  bool _hasViewPermission = false;
  bool _hasExportPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  String? get permissionError => _permissionError;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasExportPermission => _hasExportPermission;

  DataUiStatus _catalogueStatus = DataUiStatus.initial;
  String? _catalogueError;
  ReportCatalogueResponse? _catalogue;

  DataUiStatus get catalogueStatus => _catalogueStatus;
  String? get catalogueError => _catalogueError;
  ReportCatalogueResponse? get catalogue => _catalogue;
  List<ReportCatalogueGroup> get groups => _catalogue?.groups ?? const [];
  int get reportCount => _catalogue?.reportCount ?? 0;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    _permissionError = null;
    notifyListeners();
    try {
      final permissions = context.read<PermissionsProvider>();
      final results = await permissions.bulkCheckPermissions(
        requests: [
          PermissionCheckRequest(permissionFeature, PermissionAction.view),
          PermissionCheckRequest(permissionFeature, PermissionAction.export),
        ],
        userId:
            permissions.loadedUserId ??
            context.read<AuthProvider>().currentUser!.username,
        forceRefresh: forceRefresh,
      );
      _hasViewPermission = false;
      _hasExportPermission = false;
      for (final result in results) {
        switch (result.action) {
          case PermissionAction.view:
            _hasViewPermission = result.allowed;
            break;
          case PermissionAction.export:
            _hasExportPermission = result.allowed;
            break;
        }
      }
      _permissionStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _permissionStatus = DataUiStatus.error;
      _permissionError = error.message ?? 'Failed to verify report access';
    } catch (_) {
      _permissionStatus = DataUiStatus.error;
      _permissionError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchCatalogue({bool force = false}) async {
    if (!force &&
        (_catalogueStatus == DataUiStatus.loading ||
            _catalogueStatus == DataUiStatus.loaded)) {
      return;
    }
    _catalogueStatus = DataUiStatus.loading;
    _catalogueError = null;
    notifyListeners();
    try {
      final fetched = await _repository.fetchCatalogue(
        endpoint: catalogueEndpoint,
        backend: backend,
      );
      _catalogue = _filtered(fetched);
      _catalogueStatus = reportCount == 0
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _catalogueStatus = DataUiStatus.error;
      _catalogueError = error.message ?? 'Failed to load the reports catalogue';
    } catch (_) {
      _catalogueStatus = DataUiStatus.error;
      _catalogueError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  ReportCatalogueResponse _filtered(ReportCatalogueResponse response) {
    final accept = reportFilter;
    if (accept == null) return response;
    final groups = <ReportCatalogueGroup>[
      for (final group in response.groups)
        if (group.reports.any(accept))
          ReportCatalogueGroup(
            key: group.key,
            label: group.label,
            description: group.description,
            icon: group.icon,
            reports: group.reports.where(accept).toList(growable: false),
          ),
    ];
    return ReportCatalogueResponse(
      groups: groups,
      reportCount: groups.fold<int>(0, (n, g) => n + g.reports.length),
    );
  }

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _permissionError = null;
    _hasViewPermission = false;
    _hasExportPermission = false;
    _catalogueStatus = DataUiStatus.initial;
    _catalogueError = null;
    _catalogue = null;
  }
}
