import '../../models/assetManagement/asset_record_models.dart';
import '../../models/common/erp_utils_models.dart';
import '../../repositories/common/erp_api_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';
import '../../models/assetManagement/asset_choices.dart';

/// An asset that is free to hand out.
ErpOption assetFreeOption(Map<String, dynamic> json) => ErpOption(
  id: '${json['asset_pk']}',
  label: '${json['asset_name']} (${json['asset_code']})',
);

ErpOption assetProjectOption(Map<String, dynamic> json) => ErpOption(
  id: '${json['project_code']}',
  label: '${json['project_name']} (${json['project_code']})',
);

/// What an asset's filters and forms choose from.
class AssetOptions extends ErpOptionSource {
  /// The sub categories offered are this category's.
  String? categoryId;

  Map<String, String> landUnits = const {};

  AssetOptions(ErpApiRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.assetUtils);

  late final categories = picker<ErpOption>(
    'asset_categories',
    ErpOption.fromJson,
  );

  late final subCategories = picker<AssetSubCategoryOption>(
    'asset_sub_categories',
    AssetSubCategoryOption.fromJson,
    params: () => categoryId == null ? null : {'category_id': categoryId},
  );

  late final locations = picker<ErpOption>('locations', erpLocationOption);

  late final projects = picker<ErpOption>(
    'projects',
    (json) => ErpOption(
      id: '${json['code']}',
      label: '${json['name']} (${json['code']})',
    ),
  );

  late final employees = picker<ErpOption>('employees', erpEmployeeOption);

  /// The first page of every list.
  Future<void> load() => Future.wait([
    categories.load(),
    locations.load(),
    projects.load(),
    employees.load(),
    if (categoryId != null) subCategories.load(),
  ]);

  Future<void> useCompany(String? id) {
    companyId = id;
    categoryId = null;
    subCategories.reset();
    notifyListeners();
    return load();
  }

  Future<void> useCategory(String? id) async {
    if (id == categoryId) return;
    categoryId = id;
    subCategories.reset();
    notifyListeners();
    if (id != null) await subCategories.load();
  }

  Future<void> loadLandUnits() async {
    try {
      landUnits = (await repository.fetchStatic(
        ApiEndpoints.assetUtils,
      )).landUnits;
      notifyListeners();
    } catch (_) {
      // The field then offers nothing, and says so when it is required.
    }
  }
}
