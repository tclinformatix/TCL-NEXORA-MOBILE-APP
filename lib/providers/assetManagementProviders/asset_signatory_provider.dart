import 'dart:async';

import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../common/erp_feature_provider.dart';
import '../../models/common/erp_utils_models.dart';

/// Who approves asset requests: a chain of levels for one sub category.
class AssetSignatoryProvider extends ErpCompanyProvider
    implements NavigationRestorable {
  AssetSignatoryProvider(AssetSetupRepository super.repository);

  @override
  AssetSetupRepository get repository =>
      super.repository as AssetSetupRepository;

  static const feature = PermissionFeature.assetSubCategorySignatory;

  @override
  String get utilsEndpoint => ApiEndpoints.assetApprovalLevelUtils;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(feature, action),
  ];

  bool get canView => can(feature, PermissionAction.view);
  bool get canCreate => can(feature, PermissionAction.create);
  bool get canUpdate => can(feature, PermissionAction.update);
  bool get canDelete => can(feature, PermissionAction.delete);
  bool get canViewHistory => can(feature, PermissionAction.auditView);
  bool get canViewAllHistory => can(feature, PermissionAction.auditViewModel);

  // ── Pickers ───────────────────────────────────────────────────────────────

  final categoryOptions = PagedOptionList<ErpOption>();
  final subCategoryOptions = PagedOptionList<ErpOption>();
  final employeeOptions = PagedOptionList<ErpEmployee>();

  String? categoryId;
  String? subCategoryId;

  /// What is picked, by name: the pickers are in the filter drawer, so the page
  /// says it itself.
  String? categoryName;
  String? subCategoryName;

  static String? _nameOf(PagedOptionList<ErpOption> options, String? id) =>
      options.items.where((o) => o.id == id).firstOrNull?.label;

  Future<UtilsPaginatedList<T>?> _page<T>(
    String key,
    T Function(Map<String, dynamic>) parse,
    String Function(T) label,
    String? search,
    Map<String, dynamic>? pageParams, [
    Map<String, dynamic> params = const {},
  ]) async {
    final company = companyId;
    if (company == null) return null;
    try {
      return await repository.fetchUtilsPage(
        endpoint: utilsEndpoint,
        key: key,
        companyId: company,
        parse: parse,
        searchText: label,
        search: search,
        pageParams: pageParams,
        params: params,
      );
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<ErpOption>?> _categories(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _page(
    'categories',
    ErpOption.fromJson,
    (o) => o.label,
    search,
    pageParams,
  );

  Future<UtilsPaginatedList<ErpOption>?> _subCategories(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final category = categoryId;
    if (category == null) return null;
    return _page(
      'sub_categories',
      ErpOption.fromJson,
      (o) => o.label,
      search,
      pageParams,
      {'category_id': category},
    );
  }

  Future<UtilsPaginatedList<ErpEmployee>?> _employees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _page(
    'employees',
    ErpEmployee.fromJson,
    (e) => e.label,
    search,
    pageParams,
  );

  Future<void> searchCategories(String query) =>
      categoryOptions.search(query, _categories, notifyListeners);
  Future<void> loadMoreCategories() =>
      categoryOptions.loadMore(_categories, notifyListeners);
  Future<void> searchSubCategories(String query) =>
      subCategoryOptions.search(query, _subCategories, notifyListeners);
  Future<void> loadMoreSubCategories() =>
      subCategoryOptions.loadMore(_subCategories, notifyListeners);
  Future<void> searchEmployees(String query) =>
      employeeOptions.search(query, _employees, notifyListeners);
  Future<void> loadMoreEmployees() =>
      employeeOptions.loadMore(_employees, notifyListeners);

  @override
  Future<void> loadCompanyOptions() async {
    categoryOptions.setPage(await _categories(null, null));
    if (categoryId != null) {
      subCategoryOptions.setPage(await _subCategories(null, null));
    }
    // Only the form needs them, so the page does not wait.
    unawaited(searchEmployees(''));
  }

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    _clearSelection();
    categoryOptions.reset();
    employeeOptions.reset();
    notifyListeners();
    await loadCompanyOptions();
    notifyListeners();
  }

  void _clearSelection() {
    categoryId = null;
    subCategoryId = null;
    categoryName = null;
    subCategoryName = null;
    subCategoryOptions.reset();
    _clearLevels();
  }

  Future<void> selectCategory(String? id) async {
    if (id == categoryId) return;
    categoryId = id;
    categoryName = _nameOf(categoryOptions, id);
    subCategoryId = null;
    subCategoryName = null;
    subCategoryOptions.reset();
    _clearLevels();
    notifyListeners();
    if (id == null) return;
    final page = await _subCategories(null, null);
    // Another category may have been picked while this one loaded.
    if (categoryId != id) return;
    subCategoryOptions.setPage(page);
    notifyListeners();
  }

  Future<void> selectSubCategory(String? id) async {
    if (id == subCategoryId) return;
    subCategoryId = id;
    subCategoryName = _nameOf(subCategoryOptions, id);
    _clearLevels();
    notifyListeners();
    if (id != null) await fetchLevels();
  }

  // ── Levels ────────────────────────────────────────────────────────────────

  DataUiStatus levelsStatus = DataUiStatus.initial;
  String? levelsError;
  List<AssetApprovalLevel> levels = const [];
  int _token = 0;

  /// The number a new level takes: the chain cannot skip one.
  int get nextLevelNumber => levels.isEmpty ? 1 : levels.last.number + 1;

  void _clearLevels() {
    _token++;
    levels = const [];
    levelsStatus = DataUiStatus.initial;
    levelsError = null;
  }

  Future<void> fetchLevels() async {
    final company = companyId;
    final category = categoryId;
    final subCategory = subCategoryId;
    if (company == null || category == null || subCategory == null) return;
    final token = ++_token;
    levelsStatus = DataUiStatus.loading;
    levelsError = null;
    notifyListeners();
    try {
      final result = await repository.fetchApprovalLevels(
        companyId: company,
        categoryId: category,
        subCategoryId: subCategory,
      );
      if (token != _token) return;
      levels = result;
      levelsStatus = result.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (token != _token) return;
      levelsStatus = DataUiStatus.error;
      levelsError = erpErrorText(e, 'Failed to load the approval levels');
    }
    notifyListeners();
  }

  Future<bool> _change(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await fetchLevels();
    return saved;
  }

  Future<bool> createLevel(String name, List<String> employeeIds) => _change(
    () => repository.createApprovalLevel({
      'sub_category': subCategoryId,
      'level_number': nextLevelNumber,
      'name': name,
      'signatory_employee_ids': employeeIds,
    }),
    done: 'Approval level added',
    failed: 'Failed to add the approval level',
  );

  Future<bool> updateLevel(String id, String name, List<String> employeeIds) =>
      _change(
        () => repository.updateApprovalLevel(id, {
          'name': name,
          'signatory_employee_ids': employeeIds,
        }),
        done: 'Approval level updated',
        failed: 'Failed to update the approval level',
      );

  Future<bool> deleteLevel(String id) => _change(
    () => repository.deleteApprovalLevel(id),
    done: 'Approval level deleted',
    failed: 'Failed to delete the approval level',
  );

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'category': categoryId,
    'subCategory': subCategoryId,
    'categoryName': categoryName,
    'subCategoryName': subCategoryName,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    categoryId = state['category'] as String?;
    subCategoryId = state['subCategory'] as String?;
    categoryName = state['categoryName'] as String?;
    subCategoryName = state['subCategoryName'] as String?;
  }
}
