import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/procurementManagement/procurement_accounting_config_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

ErpOption _codeAndName(Map<String, dynamic> json) {
  final code = erpText(json['code']);
  final name = erpText(json['name']);
  return ErpOption(
    id: erpText(json['id']),
    label: code.isEmpty ? name : '$code - $name',
  );
}

/// The accounts and journals the form chooses from.
class ProcurementAccountingConfigOptions extends ErpOptionSource {
  ProcurementAccountingConfigOptions(
    ProcurementAccountingConfigRepository repository,
  ) : super(repository, ApiEndpoints.procurementConfigUtils);

  /// Whether the company has no accounting configuration, so there is no chart
  /// of accounts to choose from: the accounts list then holds one row that
  /// says so. Known after the first, unsearched page of any account picker.
  bool noAccountingConfig = false;

  /// One account dropdown. Each field needs its own, as a search narrows the
  /// list it is made on.
  ErpPicker<ErpOption> newAccountPicker() =>
      ErpPicker<ErpOption>((search, pageParams) async {
        final company = companyId;
        if (company == null) return null;
        try {
          final page = await repository.fetchUtilsPage<ErpOption>(
            endpoint: endpoint,
            key: 'accounts',
            companyId: company,
            parse: _codeAndName,
            searchText: (option) => option.label,
            search: search,
            pageParams: pageParams,
          );
          final accounts = page.results
              .where((option) => option.id != accountingConfigSentinelId)
              .toList(growable: false);
          if (search == null && pageParams == null) {
            noAccountingConfig = accounts.length != page.results.length;
          }
          return UtilsPaginatedList<ErpOption>(
            count: accounts.length,
            next: page.next,
            results: accounts,
          );
        } catch (_) {
          return null;
        }
      }, notifyListeners);

  /// One journal dropdown.
  ErpPicker<ErpOption> newJournalPicker() =>
      picker<ErpOption>('journal', _codeAndName);

  /// A dropdown for [field].
  ErpPicker<ErpOption> pickerFor(AccountingConfigField field) =>
      field.isJournal ? newJournalPicker() : newAccountPicker();
}
