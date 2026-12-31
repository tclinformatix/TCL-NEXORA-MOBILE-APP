import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// A category or an account: "Name (code)", as the web labels its accounts.
ErpOption _nameAndCode(Map<String, dynamic> json) {
  final code = erpText(json['code']);
  final name = erpText(json['name']);
  return ErpOption(
    id: erpText(json['id']),
    label: code.isEmpty ? name : '$name ($code)',
  );
}

/// The parents and ledger accounts a category is chosen with.
class ItemCategoryOptions extends ErpOptionSource {
  ItemCategoryOptions(ItemCategoryRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.itemCategoryUtils);

  /// The list filter's parents.
  late final parents = newParentPicker();

  /// A dropdown of parent categories, without [excluding]: a category cannot be
  /// its own parent.
  ErpPicker<ErpOption> newParentPicker({String? excluding}) =>
      ErpPicker<ErpOption>((search, pageParams) async {
        final company = companyId;
        if (company == null) return null;
        try {
          final page = await repository.fetchUtilsPage<ErpOption>(
            endpoint: endpoint,
            key: 'item_categories',
            companyId: company,
            parse: _nameAndCode,
            searchText: (option) => option.label,
            search: search,
            pageParams: pageParams,
          );
          return UtilsPaginatedList<ErpOption>(
            count: page.count,
            next: page.next,
            results: [
              for (final option in page.results)
                if (option.id != excluding) option,
            ],
          );
        } catch (_) {
          return null;
        }
      }, notifyListeners);

  /// One account dropdown. Each field needs its own, as a search narrows the
  /// list it is made on.
  ErpPicker<ErpOption> newAccountPicker() => picker<ErpOption>(
    'accounts',
    _nameAndCode,
    searchParam: 'account_search',
  );
}
