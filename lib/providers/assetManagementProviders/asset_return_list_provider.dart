import 'dart:async';

import '../../models/assetManagement/asset_return_models.dart';
import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../../utils/permission_registry.dart';
import 'asset_paged_list_provider.dart';
import 'asset_pickers.dart';

/// What a return request's filters and form choose from.
class AssetReturnOptions extends AssetOptionSource {
  String? categoryId;
  String? subCategoryId;

  AssetReturnOptions(
    AssetReturnRepository repository,
    AssetReturnScope scope, {
    super.companyId,
  }) : super(repository, scope.utilsEndpoint);

  late final categories = picker<AssetOption>(
    'categories',
    AssetOption.fromJson,
  );

  late final subCategories = picker<AssetOption>(
    'sub_categories',
    AssetOption.fromJson,
    params: () => categoryId == null ? null : {'category_id': categoryId},
  );

  /// What the employee holds, in one sub category. The server sends nothing
  /// without both ids.
  late final assignments = picker<AssetOption>(
    'assignments',
    (json) => AssetOption(
      id: '${json['pk']}',
      label: '${json['asset_name']} (${json['asset_code']})',
    ),
    params: () => categoryId == null || subCategoryId == null
        ? null
        : {'category_id': categoryId, 'sub_category_id': subCategoryId},
  );

  Future<void> useCategory(String? id) async {
    if (id == categoryId) return;
    categoryId = id;
    subCategoryId = null;
    subCategories.reset();
    assignments.reset();
    notifyListeners();
    if (id != null) await subCategories.load();
  }

  Future<void> useSubCategory(String? id) async {
    if (id == subCategoryId) return;
    subCategoryId = id;
    assignments.reset();
    notifyListeners();
    if (id != null) await assignments.load();
  }
}

/// One of the two return request lists, as [scope] says.
class AssetReturnListProvider extends AssetPagedListProvider<AssetReturnRow> {
  final AssetReturnScope scope;

  AssetReturnListProvider(AssetReturnRepository super.repository, this.scope);

  @override
  AssetReturnRepository get repository =>
      super.repository as AssetReturnRepository;

  @override
  late final AssetReturnOptions options = AssetReturnOptions(repository, scope);

  static const categoryFilter = 'category_id';
  static const subCategoryFilter = 'sub_category_id';
  static const statusFilter = 'status';

  @override
  String get utilsEndpoint => scope.utilsEndpoint;

  @override
  String get listFailure => 'Failed to load return requests';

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
  Object idOf(AssetReturnRow row) => row.id;

  @override
  Future<AssetPage<AssetReturnRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchReturns(
    scope,
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteReturn(id),
      done: 'Return request deleted',
      failed: 'Failed to delete the return request',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }
}
