import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/assetManagement/asset_choices.dart';

/// A list on a details tab that grows with "Load More".
class AssetTabList<T> {
  DataUiStatus status = DataUiStatus.initial;
  String? error;
  UtilsPaginatedList<T> page = UtilsPaginatedList<T>.initial();
  bool isLoadingMore = false;

  List<T> get items => page.results;
}

/// One category or sub category, as [kind] says.
class AssetClassDetailsProvider extends ErpFeatureProvider {
  final AssetClassKind kind;
  final String id;
  final String companyId;

  AssetClassDetailsProvider({
    required AssetSetupRepository repository,
    required this.kind,
    required this.id,
    required this.companyId,
  }) : super(repository);

  @override
  AssetSetupRepository get repository =>
      super.repository as AssetSetupRepository;

  static const _rules = PermissionFeature.assetFieldRequirement;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(kind.feature, action),
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(_rules, action),
    if (kind.isCategory)
      PermissionCheckRequest(
        PermissionFeature.assetSubCategory,
        PermissionAction.create,
      ),
    PermissionCheckRequest(PermissionFeature.asset, PermissionAction.create),
    PermissionCheckRequest(PermissionFeature.asset, PermissionAction.view),
  ];

  bool get canView => can(kind.feature, PermissionAction.view);
  bool get canUpdate => can(kind.feature, PermissionAction.update);
  bool get canDelete => can(kind.feature, PermissionAction.delete);
  bool get canViewHistory => can(kind.feature, PermissionAction.auditView);
  bool get canViewRules => can(_rules, PermissionAction.view);
  bool get canCreateRule => can(_rules, PermissionAction.create);
  bool get canUpdateRule => can(_rules, PermissionAction.update);
  bool get canDeleteRule => can(_rules, PermissionAction.delete);
  bool get canViewRuleHistory => can(_rules, PermissionAction.auditView);
  bool get canCreateSubCategory =>
      can(PermissionFeature.assetSubCategory, PermissionAction.create);
  bool get canCreateAsset =>
      can(PermissionFeature.asset, PermissionAction.create);
  bool get canViewAsset => can(PermissionFeature.asset, PermissionAction.view);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  AssetClassDetail? detail;
  ErpStatic choices = const ErpStatic();

  final subCategories = AssetTabList<AssetClassRow>();
  final assets = AssetTabList<AssetSummary>();

  /// The fields that have no rule yet, by key.
  Map<String, String> get unruledFields {
    final record = detail;
    if (record == null) return const {};
    final taken = {
      for (final rule in [...record.rules, ...record.inheritedRules])
        rule.field,
    };
    return {
      for (final field in choices.fields.entries)
        if (!taken.contains(field.value)) field.key: field.value,
    };
  }

  /// The record, the choice lists, and the tabs' first pages.
  Future<void> load() async {
    await Future.wait([_loadRecord(), _loadChoices()]);
    if (detail == null) return;
    await Future.wait([if (kind.isCategory) loadSubCategories(), loadAssets()]);
  }

  Future<void> _loadRecord() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      detail = await repository.fetchClass(kind, id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the ${kind.label.toLowerCase()}');
    }
    notifyListeners();
  }

  Future<void> _loadChoices() async {
    try {
      choices = await repository.fetchStatic(kind.utilsEndpoint);
      notifyListeners();
    } catch (_) {
      // The record still reads without them; only the forms need them.
    }
  }

  Future<void> _loadTab<T>(
    AssetTabList<T> list,
    Future<UtilsPaginatedList<T>> Function(Map<String, dynamic>? page) fetch,
  ) async {
    list.status = DataUiStatus.loading;
    list.error = null;
    notifyListeners();
    try {
      list.page = await fetch(null);
      list.status = list.items.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } catch (e) {
      list.status = DataUiStatus.error;
      list.error = erpErrorText(e, 'Failed to load the list');
    }
    notifyListeners();
  }

  Future<void> _loadMore<T>(
    AssetTabList<T> list,
    Future<UtilsPaginatedList<T>> Function(Map<String, dynamic>? page) fetch,
  ) async {
    if (list.isLoadingMore || !list.page.hasMore) return;
    list.isLoadingMore = true;
    notifyListeners();
    try {
      list.page = list.page.appendPage(
        await fetch(list.page.nextPageQueryParams),
      );
    } catch (_) {
      // What is shown stays; the button is there to try again.
    }
    list.isLoadingMore = false;
    notifyListeners();
  }

  Future<UtilsPaginatedList<AssetClassRow>> _fetchSubCategories(
    Map<String, dynamic>? page,
  ) => repository.fetchSubCategoriesOf(
    id,
    companyId: companyId,
    pageParams: page,
  );

  Future<UtilsPaginatedList<AssetSummary>> _fetchAssets(
    Map<String, dynamic>? page,
  ) => repository.fetchAssetsOf(
    kind,
    id,
    companyId: companyId,
    pageParams: page,
  );

  Future<void> loadSubCategories() =>
      _loadTab(subCategories, _fetchSubCategories);
  Future<void> loadMoreSubCategories() =>
      _loadMore(subCategories, _fetchSubCategories);
  Future<void> loadAssets() => _loadTab(assets, _fetchAssets);
  Future<void> loadMoreAssets() => _loadMore(assets, _fetchAssets);

  // ── Writes ────────────────────────────────────────────────────────────────

  Future<bool> update(Map<String, dynamic> data) async {
    final saved = await save(
      () => repository.updateClass(kind, id, data),
      done: '${kind.label} updated',
      failed: 'Failed to update the ${kind.label.toLowerCase()}',
    );
    if (saved) await _loadRecord();
    return saved;
  }

  Future<bool> delete() => save(
    () => repository.deleteClass(kind, id),
    done: '${kind.label} deleted',
    failed: 'Failed to delete the ${kind.label.toLowerCase()}',
  );

  Future<bool> createSubCategory(Map<String, dynamic> data) async {
    final saved = await save(
      () => repository.createClass(AssetClassKind.subCategory, {
        'company_id': companyId,
        ...data,
      }),
      done: 'Asset Sub Category created',
      failed: 'Failed to create the asset sub category',
    );
    if (saved) await loadSubCategories();
    return saved;
  }

  Future<bool> _changeRules(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await _loadRecord();
    return saved;
  }

  Future<bool> addRule(String field, String level) => _changeRules(
    () => repository.createRule(kind, id, {
      'company_id': companyId,
      'field_name': field,
      'requirement': level,
    }),
    done: 'Field rule added',
    failed: 'Failed to add the field rule',
  );

  Future<bool> updateRule(String ruleId, String level) => _changeRules(
    () => repository.updateRule(kind, id, ruleId, level),
    done: 'Field rule updated',
    failed: 'Failed to update the field rule',
  );

  Future<bool> deleteRule(String ruleId) => _changeRules(
    () => repository.deleteRule(kind, id, ruleId),
    done: 'Field rule deleted',
    failed: 'Failed to delete the field rule',
  );
}
