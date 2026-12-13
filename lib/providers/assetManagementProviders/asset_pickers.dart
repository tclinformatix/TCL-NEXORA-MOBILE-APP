import 'package:flutter/foundation.dart';

import '../../models/assetManagement/asset_record_models.dart';
import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/assetManagementRepositories/asset_api_repository.dart';
import '../../utils/api_endpoints.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One dropdown over a utils list: searched and paged by the server.
class AssetPicker<T extends AssetOption> {
  final PagedOptionFetcher<T> _fetch;
  final VoidCallback _notify;
  final _list = PagedOptionList<T>();
  int _loads = 0;

  AssetPicker(this._fetch, this._notify);

  /// The utils list [key] of [endpoint], for the company [companyId] gives.
  /// [params] adds to the query, and returns null while there is nothing to
  /// ask for.
  factory AssetPicker.utils({
    required AssetApiRepository repository,
    required String endpoint,
    required String key,
    required T Function(Map<String, dynamic>) parse,
    required String? Function() companyId,
    Map<String, dynamic>? Function()? params,
    required VoidCallback notify,
  }) => AssetPicker((search, pageParams) async {
    final company = companyId();
    final extra = params == null ? const <String, dynamic>{} : params();
    if (company == null || extra == null) return null;
    try {
      return await repository.fetchUtilsPage(
        endpoint: endpoint,
        key: key,
        companyId: company,
        parse: parse,
        searchText: (option) => option.label,
        search: search,
        pageParams: pageParams,
        params: extra,
      );
    } catch (_) {
      return null;
    }
  }, notify);

  List<T> get items => _list.items;
  bool get hasMore => _list.hasMore;
  bool get isLoadingMore => _list.isLoadingMore;

  T? byId(String? id) => items.where((o) => o.id == id).firstOrNull;

  /// The first page, dropping whatever was loaded or searched before.
  Future<void> load() async {
    final load = ++_loads;
    _list.reset();
    final UtilsPaginatedList<T>? page = await _fetch(null, null);
    // Reset or loaded again in the meantime.
    if (load != _loads) return;
    _list.setPage(page);
    _notify();
  }

  void reset() {
    _loads++;
    _list.reset();
  }

  Future<void> search(String query) => _list.search(query, _fetch, _notify);

  Future<void> loadMore() => _list.loadMore(_fetch, _notify);
}

AssetOption assetLocationOption(Map<String, dynamic> json) => AssetOption(
  id: '${json['id']}',
  label: json['location_name']?.toString() ?? '',
);

AssetOption assetEmployeeOption(Map<String, dynamic> json) {
  final employee = AssetEmployee.fromJson(json);
  return AssetOption(id: employee.id, label: employee.label);
}

/// An asset that is free to hand out.
AssetOption assetFreeOption(Map<String, dynamic> json) => AssetOption(
  id: '${json['asset_pk']}',
  label: '${json['asset_name']} (${json['asset_code']})',
);

AssetOption assetProjectOption(Map<String, dynamic> json) => AssetOption(
  id: '${json['project_code']}',
  label: '${json['project_name']} (${json['project_code']})',
);

/// The dropdowns of one page's utils [endpoint], for one company.
abstract class AssetOptionSource extends SafeChangeNotifier {
  final AssetApiRepository repository;
  final String endpoint;
  String? companyId;

  AssetOptionSource(this.repository, this.endpoint, {this.companyId});

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  /// A dropdown over the utils list [key].
  AssetPicker<T> picker<T extends AssetOption>(
    String key,
    T Function(Map<String, dynamic>) parse, {
    Map<String, dynamic>? Function()? params,
  }) => AssetPicker<T>.utils(
    repository: repository,
    endpoint: endpoint,
    key: key,
    parse: parse,
    companyId: () => companyId,
    params: params,
    notify: notifyListeners,
  );
}

/// What an asset's filters and forms choose from.
class AssetOptions extends AssetOptionSource {
  /// The sub categories offered are this category's.
  String? categoryId;

  Map<String, String> landUnits = const {};

  AssetOptions(AssetApiRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.assetUtils);

  late final categories = picker<AssetOption>(
    'asset_categories',
    AssetOption.fromJson,
  );

  late final subCategories = picker<AssetSubCategoryOption>(
    'asset_sub_categories',
    AssetSubCategoryOption.fromJson,
    params: () => categoryId == null ? null : {'category_id': categoryId},
  );

  late final locations = picker<AssetOption>('locations', assetLocationOption);

  late final projects = picker<AssetOption>(
    'projects',
    (json) => AssetOption(
      id: '${json['code']}',
      label: '${json['name']} (${json['code']})',
    ),
  );

  late final employees = picker<AssetOption>('employees', assetEmployeeOption);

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
