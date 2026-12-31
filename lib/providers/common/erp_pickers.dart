import 'package:flutter/foundation.dart';

import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/common/erp_api_repository.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../safe_change_notifier.dart';

/// One dropdown over a utils list: searched and paged by the server.
class ErpPicker<T extends ErpOption> {
  final PagedOptionFetcher<T> _fetch;
  final VoidCallback _notify;
  final _list = PagedOptionList<T>();
  int _loads = 0;

  ErpPicker(this._fetch, this._notify);

  /// The utils list [key] of [endpoint], for the company [companyId] gives.
  /// [params] adds to the query, and returns null while there is nothing to
  /// ask for.
  factory ErpPicker.utils({
    required ErpApiRepository repository,
    required String endpoint,
    required String key,
    required T Function(Map<String, dynamic>) parse,
    required String? Function() companyId,
    Map<String, dynamic>? Function()? params,
    String? searchParam,
    required VoidCallback notify,
  }) => ErpPicker((search, pageParams) async {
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
        searchParam: searchParam,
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

  Future<void> search(String query) {
    // A first page still on its way would land over the search's results.
    _loads++;
    return _list.search(query, _fetch, _notify);
  }

  Future<void> loadMore() => _list.loadMore(_fetch, _notify);
}

ErpOption erpLocationOption(Map<String, dynamic> json) => ErpOption(
  id: '${json['id']}',
  label: json['location_name']?.toString() ?? '',
);

/// "Name (code)", as the web labels its accounts and categories.
ErpOption erpNameAndCodeOption(Map<String, dynamic> json) {
  final code = erpText(json['code']);
  final name = erpText(json['name']);
  return ErpOption(
    id: erpText(json['id']),
    label: code.isEmpty ? name : '$name ($code)',
  );
}

ErpOption erpEmployeeOption(Map<String, dynamic> json) {
  final employee = ErpEmployee.fromJson(json);
  return ErpOption(id: employee.id, label: employee.label);
}

/// The dropdowns of one page's utils [endpoint], for one company.
abstract class ErpOptionSource extends SafeChangeNotifier {
  final ErpApiRepository repository;
  final String endpoint;
  String? companyId;

  ErpOptionSource(this.repository, this.endpoint, {this.companyId});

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
  ErpPicker<T> picker<T extends ErpOption>(
    String key,
    T Function(Map<String, dynamic>) parse, {
    Map<String, dynamic>? Function()? params,
    String? searchParam,
  }) => ErpPicker<T>.utils(
    repository: repository,
    endpoint: endpoint,
    key: key,
    parse: parse,
    companyId: () => companyId,
    params: params,
    searchParam: searchParam,
    notify: notifyListeners,
  );
}

/// For a list whose only filter is the company: it has nothing to choose from.
class ErpNoOptions extends ErpOptionSource {
  ErpNoOptions(super.repository, super.endpoint);
}
