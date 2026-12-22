import 'package:material_ui/material_ui.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fxrate_form_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/accounting/configuration/currency_model.dart';
import '../../../models/permission_models.dart';
import '../../../providers/accounting/accounting_configuration_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_endpoints.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/filters/searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../../utils/date_formats.dart';

class FxRates extends StatefulWidget {
  final Function() refresh;
  const FxRates({super.key, required this.refresh});

  @override
  State<FxRates> createState() => _FxRatesState();
}

class _FxRatesState extends State<FxRates> {
  final TextEditingController _searchController = TextEditingController();
  final _filterExpansibleController = ExpansibleController();

  List<FxRateModel> get _filteredFxRates {
    final provider = context.read<AccountingConfigurationProvider>();
    final searchQuery = _searchController.text.toLowerCase().trim();
    final selectedCurrency = provider.selectedCurrencyFilter;

    List<FxRateModel> filteredRates = List.from(provider.fxRates);

    // Apply currency filter if selected
    if (selectedCurrency != null) {
      filteredRates = filteredRates.where((fxRate) {
        return fxRate.fromCurrencyCode == selectedCurrency.code ||
            fxRate.toCurrencyCode == selectedCurrency.code;
      }).toList();
    }

    // Apply search filter if search query is not empty
    if (searchQuery.isNotEmpty) {
      filteredRates = filteredRates.where((fxRate) {
        return fxRate.fromCurrencyCode.toLowerCase().contains(searchQuery) ||
            fxRate.toCurrencyCode.toLowerCase().contains(searchQuery) ||
            fxRate.rate.toLowerCase().contains(searchQuery);
      }).toList();
    }

    return filteredRates;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AccountingConfigurationProvider>().updateTabIndex(
          DefaultTabController.of(context).index
      );
    });
    widget.refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterExpansibleController.dispose();
    super.dispose();
  }

  // void _refresh() {
  //   WidgetsBinding.instance.addPostFrameCallback((_) {
  //     final provider = context.read<AccountingConfigurationProvider>();
  //     final selectedCompanyUuid = provider.selectedCompanyUuid;
  //     if (selectedCompanyUuid != null) {
  //       provider.fetchCurrencies();
  //       provider.fetchFxRates();
  //     }
  //   });
  // }

  Future<void> _openCreateModal(BuildContext context) async {
    final FxRateModel? result = await showAppSheet<FxRateModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFxRateFormModal(
        mode: AccountingConfigurationFxRateFormMode.create,
        companyUuid:
            context
                .read<AccountingConfigurationProvider>()
                .selectedCompanyUuid ??
            '',
        currencies: context.read<AccountingConfigurationProvider>().currencies,
      ),
    );

    if (result == null || !context.mounted) return;

    await context.read<AccountingConfigurationProvider>().createFxRate(
      fxRate: result,
    );
  }

  @override
  Widget build(BuildContext context) {
    // The tabs share one provider: rebuild only for what this one shows.
    context.select<AccountingConfigurationProvider, Object?>(
      (p) => (
        p.fxRates,
        p.fxRatesStatus,
        p.fxRatesError,
        p.currencies,
        p.currenciesStatus,
        p.currenciesError,
        p.selectedCurrencyFilter,
        p.hasViewPermission,
        p.hasCreatePermission,
        p.hasAuditViewPermission,
      ),
    );
    final provider = context.read<AccountingConfigurationProvider>();
    return Scaffold(
      floatingActionButton: provider.fxRates.isNotEmpty && provider.fxRatesStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewPermission
          ? ExpandableFab(
              children: [
                if (provider.hasAuditViewPermission)...[
                  ActionButton(
                    onPressed: () {
                      showAppSheet(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        requestFocus: false,
                        builder: (context) => AuditHistoryModal(
                          baseEndpoint: ApiEndpoints.accountingFxRatesHistory,
                          fallbackModelName: 'FX Rate',
                          extraQueryParams: {'company_uuid': provider.selectedCompanyUuid ?? ''},
                        ),
                      );
                    },
                    icon: Icons.history_rounded,
                    color: AppTheme.secondaryColor,
                    tooltip: 'View FX Rate History',
                  ),
                ],

                if (provider.hasCreatePermission)...[
                  ActionButton(
                    onPressed: () => _openCreateModal(context),
                    icon: Icons.add_rounded,
                    color: AppTheme.primaryColor,
                    tooltip: 'Add New FX Rate',
                  ),
                ],

              ],
            ) : null
          : provider.currencies.length < 2
          ? null
          : provider.hasCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () => _openCreateModal(context),
              tooltip: 'Add New FX Rate',
              child: const Icon(Icons.add_rounded),
            ) : null,
      body: !provider.hasViewPermission
          ? NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.accountingConfiguration,
                PermissionAction.view
              )
            )
          : provider.fxRatesStatus == DataUiStatus.loading
          ? const GenericSkeletonLoader(
              itemCount: 7,
              itemHeight: 110,
            )
          : provider.fxRatesStatus == DataUiStatus.error
          ? Center(
              child: Text(
                provider.fxRatesError ?? 'Failed to load FX rates',
              ),
            )
          : provider.fxRatesStatus == DataUiStatus.empty
          ? _noConfigView(provider.currencies.length)
          : provider.fxRatesStatus == DataUiStatus.initial
          ? const SizedBox.shrink()
          : _buildFxRatesView(_filteredFxRates, provider.currencies),
    );
  }

  Widget _buildFxRatesView(
    List<FxRateModel> fxRates,
    List<CurrencyModel> currencies,
  ) {
    final filteredFxRates = _filteredFxRates;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            sliver: SliverToBoxAdapter(
              child: Expansible(
                headerBuilder: (context, animation) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search by currency codes or rate...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      onChanged: (value) {
                        setState(() {});
                      },
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.clear_rounded, size: 20),
                            )
                          : null,
                      suffixIcon: IconButton(
                        tooltip: _filterExpansibleController.isExpanded
                            ? 'Close Filters'
                            : 'Open Filters',
                        onPressed: () {
                          if (_filterExpansibleController.isExpanded) {
                            _filterExpansibleController.collapse();
                          } else {
                            _filterExpansibleController.expand();
                          }
                        },
                        icon: Badge(
                          isLabelVisible: context.read<AccountingConfigurationProvider>().activeFilterCount > 0,
                          label: Text('${context.read<AccountingConfigurationProvider>().activeFilterCount}'),
                          child: Icon(
                            _filterExpansibleController.isExpanded
                                ? Icons.filter_alt_off_rounded
                                : Icons.filter_alt_rounded,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                bodyBuilder: (context, animation) {
                  final provider = context
                      .read<AccountingConfigurationProvider>();

                  if (provider.currenciesStatus ==
                      DataUiStatus.loading) {
                    return const FiltersListSkeletonLoader(itemCount: 1);
                  } else if (provider.currenciesStatus ==
                      DataUiStatus.loaded) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: SearchableDropdown(
                        isDense: false,
                        label: 'Currency',
                        icon: Icons.attach_money_rounded,
                        defaultValue: 'All Currencies',
                        selectedValue: provider.selectedCurrencyFilter != null
                            ? "${provider.selectedCurrencyFilter?.code} - ${provider.selectedCurrencyFilter?.name}"
                            : null,
                        values: provider.currencies
                            .map((e) => "${e.code} - ${e.name}")
                            .toList(),
                        onChanged: (value) {
                          if (value == null || value == 'All Currencies') {
                            provider.setSelectedCurrencyFilter(null);
                            return;
                          }
                          final matches = provider.currencies
                              .where((c) => "${c.code} - ${c.name}" == value)
                              .toList();
                          provider.setSelectedCurrencyFilter(
                            matches.isEmpty ? null : matches.first,
                          );
                        },
                      ),
                    );
                  } else {
                    return const SizedBox.shrink();
                  }
                },
                expansibleBuilder: (context, header, body, animation) {
                  return Column(children: [header, body]);
                },
                controller: _filterExpansibleController,
              ),
            ),
          ),

          if (filteredFxRates.isEmpty && _searchController.text.isNotEmpty) ...[
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 100,
                      color: Colors.grey.withAlpha(120),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No results found',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            SliverList.separated(
              itemBuilder: (context, index) {
                final fxRate = filteredFxRates[index];
                return FxRateListTile(fxRate: fxRate, currencies: currencies);
              },
              separatorBuilder: (context, index) {
                return const SizedBox(height: 8);
              },
              itemCount: filteredFxRates.length,
            ),
          ],
        ],
      ),
    );
  }

  Widget _noConfigView(int currenciesLength) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (currenciesLength < 2) ...[
            const OutlinedInfoCard(
              icon: Icons.warning_amber_rounded,
              message:
                  "You need at least 2 currencies to create FX rates. Please add currencies first.",
              color: Colors.orangeAccent,
            ),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    const Icon(Icons.currency_exchange_rounded, size: 60),
                    const SizedBox(height: 12),
                    Text(
                      'No FX Rates Found',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "No foreign exchange rates have been configured yet.",
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: currenciesLength < 2
                          ? null
                          : () => _openCreateModal(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Add First FX Rate'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FxRateListTile extends StatelessWidget {
  final FxRateModel fxRate;
  final List<CurrencyModel> currencies;

  const FxRateListTile({
    super.key,
    required this.fxRate,
    required this.currencies,
  });

  Future<void> _openEditModal(
    BuildContext context, {
    required FxRateModel existing,
  }) async {
    final FxRateModel? result = await showAppSheet<FxRateModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFxRateFormModal(
        mode: AccountingConfigurationFxRateFormMode.edit,
        companyUuid: existing.companyUuid,
        initialFxRate: existing,
        currencies: currencies,
      ),
    );

    if (result == null || !context.mounted) return;

    await context.read<AccountingConfigurationProvider>().updateFxRate(
      fxRateUuid: existing.id,
      oldRate: double.parse(existing.rate),
      newRate: double.parse(result.rate),
    );
  }

  void _openViewModal(
    BuildContext context, {
    required FxRateModel existing,
  }) async {
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFxRateFormModal(
        mode: AccountingConfigurationFxRateFormMode.view,
        companyUuid: existing.companyUuid,
        initialFxRate: existing,
        currencies: currencies,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AccountingConfigurationProvider>();
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Row(
          children: [
            CurrencyCodeChip(code: fxRate.fromCurrencyCode),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_right_alt_rounded),
            const SizedBox(width: 4),
            CurrencyCodeChip(code: fxRate.toCurrencyCode),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            TitleValueText(title: "Exchange Rate: ", value: fxRate.rate),
            TitleValueText(
              title: "Date: ",
              value: dateFormat('dd-MM-yyyy').format(fxRate.date),
            ),
          ],
        ),
        trailing: PopupMenuButton(
          padding: EdgeInsets.zero,
          itemBuilder: (context) => [
            if (provider.hasViewPermission)...[
              PopupMenuItem(
                onTap: () => _openViewModal(context, existing: fxRate),
                child: const Text("View Details"),
              ),
            ],

            if (provider.hasAuditViewPermission && provider.fxRateHistoryById != null)...[
              PopupMenuItem(
                onTap: () {
                  showAppSheet(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (context) => Consumer<AccountingConfigurationProvider>(
                      builder: (context, provider, _) {
                        return AuditHistoryByIdModal(
                          fetchAuditHistory: () => provider.fetchHistoryById(id: fxRate.id),
                          title: 'FX Rate History',
                          moduleHeaderWidget: _fxRateHeader(
                            context,
                            fxRate.fromCurrencyCode,
                            fxRate.toCurrencyCode,
                            fxRate.rate,
                          ),
                          data: provider.fxRateHistoryById!,
                          status: provider.fxRateHistoryByIdStatus,
                          error: provider.fxRateHistoryByIdError,
                        );
                      }
                    ),
                  );
                },
                child: const Text("View Edit History"),
              ),
            ],

            if (provider.hasEditPermission)...[
              PopupMenuItem(
                onTap: () => _openEditModal(context, existing: fxRate),
                child: const Text("Edit FX Rate"),
              ),
            ],

            if (provider.hasDeletePermission)...[
              PopupMenuItem(
                onTap: () {
                  showAppDialog(
                    context: context,
                    builder: (context) => _DeleteFxRateDialog(
                      fxRate: fxRate,
                      onDelete: () async {
                        await context
                            .read<AccountingConfigurationProvider>()
                            .deleteFxRate(fxRate.id);
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
                child: const Text("Delete FX Rate"),
              ),
            ],

          ],
        ),
      ),
    );
  }

  Widget _fxRateHeader(BuildContext context, String? fromCurrency, String? toCurrency, String? rate) {
    return RichText(
      text: TextSpan(
        text: fromCurrency,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        children: [
          TextSpan(
            text: ' to ',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          TextSpan(
            text: toCurrency,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          TextSpan(
            text: ' (Rate: $rate)',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _DeleteFxRateDialog extends StatelessWidget {
  final FxRateModel fxRate;
  final Function()? onDelete;

  const _DeleteFxRateDialog({required this.fxRate, this.onDelete});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.warning_amber_rounded, size: 48),
      iconColor: AppTheme.dangerColor,
      titlePadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.all(16),
      actionsPadding: const EdgeInsets.all(16),
      title: Text(
        "Delete FX Rate",
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(color: AppTheme.dangerColor),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Are you sure you want to delete this FX rate?",
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Text("${fxRate.fromCurrencyCode}/${fxRate.toCurrencyCode}"),
          ),
          const SizedBox(height: 16),
          Text(
            "This action can not be undone.",
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text("Cancel"),
        ),
        ElevatedButton.icon(
          onPressed: onDelete,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.dangerColor,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.delete_rounded),
          label: const Text("Delete"),
        ),
      ],
    );
  }
}
