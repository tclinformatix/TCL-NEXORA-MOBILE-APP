import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/inventoryManagement/item_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/erp_feature_provider.dart';
import 'item_options.dart';

/// What the item form does, from whichever page opened it: its choices, making
/// a category or sub-category on the way, and saving a new item.
class ItemFormProvider extends ErpFeatureProvider {
  final ItemCategoryRepository categoryRepository;
  final ItemSubCategoryRepository subCategoryRepository;
  final String companyId;

  ItemFormProvider({
    required ItemRepository repository,
    required this.categoryRepository,
    required this.subCategoryRepository,
    required this.companyId,
  }) : super(repository);

  @override
  ItemRepository get repository => super.repository as ItemRepository;

  late final options = ItemOptions(repository, companyId: companyId);

  /// Keys to names, as the server sends them.
  Map<String, String> valuationMethods = const {};

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    PermissionCheckRequest(
      PermissionFeature.itemCategory,
      PermissionAction.create,
    ),
    PermissionCheckRequest(
      PermissionFeature.itemSubCategory,
      PermissionAction.create,
    ),
  ];

  bool get canCreateCategory =>
      can(PermissionFeature.itemCategory, PermissionAction.create);
  bool get canCreateSubCategory =>
      can(PermissionFeature.itemSubCategory, PermissionAction.create);

  @override
  void dispose() {
    options.dispose();
    super.dispose();
  }

  Future<void> loadChoices() async {
    try {
      valuationMethods = (await repository.fetchStatic(
        ApiEndpoints.itemUtils,
      )).choice('valuation_method');
      notifyListeners();
    } catch (e) {
      CustomToast.showToast(
        erpErrorText(e, 'Failed to load options.'),
        type: ToastType.error,
      );
    }
  }

  /// The new item, or null when the server refused (it is said so).
  Future<ItemDetail?> create(ItemDraft draft) async {
    ItemDetail? created;
    await save(
      () async =>
          created = await repository.create(companyId: companyId, draft: draft),
      done: 'Item created successfully.',
      failed: 'Failed to create item.',
    );
    return created;
  }

  Future<ErpOption?> createCategory(ItemCategoryDraft draft) async {
    ItemCategory? created;
    await save(
      () async => created = await categoryRepository.create(
        companyId: companyId,
        draft: draft,
      ),
      done: 'Item Category created successfully.',
      failed: 'Failed to create item category.',
    );
    final category = created;
    return category == null
        ? null
        : ErpOption(
            id: category.id,
            label: category.code.isEmpty
                ? category.name
                : '${category.name} (${category.code})',
          );
  }

  /// The new sub-category and the category it was filed under.
  Future<ErpOption?> createSubCategory(String categoryId, String name) async {
    ErpOption? option;
    await save(
      () async {
        final created = await subCategoryRepository.create(
          categoryId: categoryId,
          name: name,
        );
        option = ErpOption(
          id: created.id,
          label: created.code.isEmpty
              ? created.name
              : '${created.name} (${created.code})',
        );
      },
      done: 'Item Subcategory created successfully.',
      failed: 'Failed to create item subcategory.',
    );
    return option;
  }
}
