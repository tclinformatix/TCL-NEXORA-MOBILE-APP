import 'dart:async';

import '../../models/assetManagement/asset_request_models.dart';
import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_request_repository.dart';
import '../../utils/permission_registry.dart';
import 'asset_paged_list_provider.dart';
import 'asset_pickers.dart';

/// What a request's filters and forms choose from.
class AssetRequestOptions extends AssetOptionSource {
  /// The sub categories offered are this category's.
  String? categoryId;

  /// The assets offered for an assignment are this sub category's.
  String? subCategoryId;

  AssetRequestOptions(
    AssetRequestRepository repository,
    AssetRequestScope scope, {
    super.companyId,
  }) : super(repository, scope.utilsEndpoint);

  late final categories = picker<AssetOption>(
    'categories',
    AssetOption.fromJson,
  );

  late final subCategories = picker<AssetOption>(
    'sub_categories',
    (json) => AssetOption(
      id: '${json['id']}',
      label: (json['sub_category_name'] ?? json['name'])?.toString() ?? '',
    ),
    params: () => categoryId == null ? null : {'category_id': categoryId},
  );

  late final projects = picker<AssetOption>(
    'projects',
    (json) => AssetOption(
      id: '${json['project_code']}',
      label: '${json['project_name']} (${json['project_code']})',
    ),
  );

  /// Assets that are free to hand out. Only the all-requests utils has them.
  late final assets = picker<AssetOption>(
    'assets',
    (json) => AssetOption(
      id: '${json['asset_pk']}',
      label: '${json['asset_name']} (${json['asset_code']})',
    ),
    params: () => {
      'category_id': ?categoryId,
      'sub_category_id': ?subCategoryId,
    },
  );

  late final locations = picker<AssetOption>('locations', assetLocationOption);

  Future<void> useCategory(String? id) async {
    if (id == categoryId) return;
    categoryId = id;
    subCategories.reset();
    notifyListeners();
    if (id != null) await subCategories.load();
  }
}

/// One of the two request lists, as [scope] says.
class AssetRequestListProvider extends AssetPagedListProvider<AssetRequestRow> {
  final AssetRequestScope scope;

  AssetRequestListProvider(AssetRequestRepository super.repository, this.scope);

  @override
  AssetRequestRepository get repository =>
      super.repository as AssetRequestRepository;

  @override
  late final AssetRequestOptions options = AssetRequestOptions(
    repository,
    scope,
  );

  static const categoryFilter = 'category_id';
  static const subCategoryFilter = 'sub_category_id';
  static const statusFilter = 'status';
  static const typeFilter = 'request_type';
  static const projectFilter = 'project_code';

  @override
  String get utilsEndpoint => scope.utilsEndpoint;

  @override
  String get listFailure => 'Failed to load asset requests';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
      if (scope.isMine) ...[PermissionAction.create, PermissionAction.delete],
    ])
      PermissionCheckRequest(scope.feature, action),
  ];

  bool get canView => can(scope.feature, PermissionAction.view);
  bool get canCreate =>
      scope.isMine && can(scope.feature, PermissionAction.create);
  bool get canDelete =>
      scope.isMine && can(scope.feature, PermissionAction.delete);
  bool get canViewHistory => can(scope.feature, PermissionAction.auditView);
  bool get canViewAllHistory =>
      can(scope.feature, PermissionAction.auditViewModel);

  @override
  Future<void> loadOptions() async {
    options.categoryId = filter(categoryFilter);
    options.subCategories.reset();
    await Future.wait([
      options.categories.load(),
      options.projects.load(),
      if (options.categoryId != null) options.subCategories.load(),
    ]);
  }

  @override
  void onFilterChanged(String key, String? value, Map<String, String> filters) {
    if (key != categoryFilter) return;
    // A sub category belongs to one category.
    filters.remove(subCategoryFilter);
    unawaited(options.useCategory(value));
  }

  @override
  Future<AssetPage<AssetRequestRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
  }) => repository.fetchRequests(
    scope,
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
  );

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteRequest(id),
      done: 'Asset request deleted',
      failed: 'Failed to delete the asset request',
    );
    if (deleted) await fetch();
    return deleted;
  }
}
