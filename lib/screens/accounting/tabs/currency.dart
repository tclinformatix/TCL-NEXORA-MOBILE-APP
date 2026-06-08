
import 'package:flutter/material.dart';
import 'package:nexora/modals/accounting/accounting_config_currency_form_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';

import '../../../models/permission_models.dart';
import '../../../providers/accounting/accounting_configuration_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/expandable_fab.dart';

class Currency extends StatefulWidget {
  final Function() refresh;
  const Currency({super.key, required this.refresh});

  @override
  State<Currency> createState() => _CurrencyState();
}

class _CurrencyState extends State<Currency> {

  final TextEditingController _searchController = TextEditingController();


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
    super.dispose();
  }

  // void _refresh() {
  //   WidgetsBinding.instance.addPostFrameCallback((_) {
  //     final provider = context.read<AccountingConfigurationProvider>();
  //     final uuid = provider.selectedCompanyUuid;
  //     if (uuid != null) {
  //       provider.fetchCurrencies();
  //     }
  //   });
  // }

  Future<void> _openCreateModal(BuildContext context) async {
    final CurrencyModel? result = await showModalBottomSheet<CurrencyModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AccountingConfigCurrencyFormModal(
        mode: AccountingConfigurationCurrencyFormMode.create,
      ),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingConfigurationProvider>().createCurrency(currency: result);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AccountingConfigurationProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          floatingActionButton: provider.currencies.isNotEmpty && provider.currenciesStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewPermission
              ? ExpandableFab(
            distance: 112,
            children: [
              if (provider.hasAuditViewPermission)...[
                ActionButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      requestFocus: false,
                      builder: (context) => Consumer<AccountingConfigurationProvider>(
                        builder: (context, provider, _) {
                          return AuditHistoryModal(
                            fetchHistory: () => provider.fetchCurrencyHistory(force: true),
                            modelHistory: provider.currencyHistory,
                            status: provider.currencyHistoryStatus,
                            error: provider.currencyHistoryError,
                            // historyType: AccountingHistoryType.currency,
                          );
                        }
                      ),
                    );
                  },
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'View Currency History',
                ),
              ],

              if (provider.hasCreatePermission)...[
                ActionButton(
                  onPressed: () => _openCreateModal(
                    context,
                  ),
                  icon: Icons.add_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'Add New Currency',
                ),
              ],
            ],
          ) : null
          : provider.hasCreatePermission ?
          FloatingActionButton(
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
            onPressed: () => _openCreateModal(context),
            tooltip: 'Add New Currency',
            child: const Icon(Icons.add_rounded),
          ) : null,
          body: !provider.hasViewPermission
            ? NoPermissionDialog(
                requiredPermission: PermissionCheckRequest(
                  PermissionFeature.accountingConfiguration,
                  PermissionAction.view
                )
              ) :
            provider.currenciesStatus == DataUiStatus.loading ?
            const GenericSkeletonLoader(itemCount: 7, itemHeight: 80) :
            provider.currenciesStatus == DataUiStatus.error ?
            Center(child: Text(provider.currenciesError ?? 'Failed to load currencies')) :
            provider.currenciesStatus == DataUiStatus.empty || provider.currencies.isEmpty ? _noConfigView() :
            provider.currenciesStatus == DataUiStatus.initial ? const SizedBox.shrink() :
            _buildCurrenciesView(provider.currencies),
        );
      }
    );
  }

  Widget _buildCurrenciesView(List<CurrencyModel> currencies) {
    final filteredCurrencies = currencies.where((currency) {
      final query = _searchController.text.toLowerCase();
      return currency.name.toLowerCase().contains(query) ||
          currency.code.toLowerCase().contains(query) ||
          currency.symbol.toLowerCase().contains(query);
    }).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search',
                  prefixIcon: const Icon(Icons.search_rounded),
                  onChanged: (value) {
                    setState(() {});
                  },
                  suffixIcon: _searchController.text.isNotEmpty ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.clear_rounded, size: 20),
                  ) : null,
                ),
              ),
            ),
          ),

          if (filteredCurrencies.isEmpty && _searchController.text.isNotEmpty)...[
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
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            )
          ]
          else...[
            SliverList.separated(
              itemBuilder: (context, index) {
                final currency = filteredCurrencies[index];
                return CurrencyListTile(currency: currency);
              },
              separatorBuilder: (context, index) {
                return const SizedBox(height: 8);
              },
              itemCount: filteredCurrencies.length,
            )
          ]
        ],
      ),
    );
  }

  Widget _noConfigView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Icon(Icons.attach_money_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Currencies Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                "No currencies have been configured yet.",
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _openCreateModal(context),
                icon: const Icon(Icons.add),
                label: const Text('Add First Currency'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CurrencyListTile extends StatelessWidget {
  final CurrencyModel currency;
  const CurrencyListTile({super.key, required this.currency});

  Future<void> _openEditModal(BuildContext context, {required CurrencyModel existing}) async {
    final CurrencyModel? result = await showModalBottomSheet<CurrencyModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigCurrencyFormModal(
        mode: AccountingConfigurationCurrencyFormMode.edit,
        initialCurrency: existing,
      ),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingConfigurationProvider>().updateCurrency(existing: currency, currency: result);
  }

  void _openViewModal(BuildContext context, {required CurrencyModel existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigCurrencyFormModal(
        mode: AccountingConfigurationCurrencyFormMode.view,
        initialCurrency: existing,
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
        leading: CurrencyCodeChip(code: currency.code),
        title: Text("${currency.name} (${currency.symbol})"),
        subtitle: RichText(
          text: TextSpan(
            text: "Precision: ",
            style: Theme.of(context).textTheme.labelLarge,
            children: [
              TextSpan(
                text: "${currency.precision.toString()} decimals",
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold
                ),
              )
            ]
          ),
        ),
        trailing: PopupMenuButton(
          padding: EdgeInsets.zero,
          itemBuilder: (context) => [
            if (provider.hasViewPermission)...[
              PopupMenuItem(
                onTap: () => _openViewModal(context, existing: currency),
                child: const Text("View Details"),
              ),
            ],

            if (provider.hasAuditViewPermission && provider.historyById() != null)...[
              PopupMenuItem(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (context) {

                      return Consumer<AccountingConfigurationProvider>(
                        builder: (context, provider, _) {
                          return AuditHistoryByIdModal(
                            fetchAuditHistory: () => provider.fetchCurrencyHistoryById(currencyId: currency.id.toString(),),
                            title: 'Currency History',
                            moduleHeaderWidget: _currencyHeader(currency),
                            data: provider.historyById()!,
                            status: provider.historyByIdStatus(),
                            error: provider.historyByIdError(),
                          );
                        }
                      );
                    },
                  );
                },
                child: const Text("View Edit History"),
              ),
            ],

            if (provider.hasEditPermission)...[
              PopupMenuItem(
                onTap: () => _openEditModal(context, existing: currency),
                child: const Text("Edit Currency"),
              ),
            ],

            if (provider.hasDeletePermission)...[
              PopupMenuItem(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => _DeleteCurrencyDialog(
                      currency: currency,
                      onDelete: () async {
                        await provider.deleteCurrency(currency.id);
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
                child: const Text("Delete Currency"),
              ),
            ],

          ]
        ),
      ),
    );
  }

  Widget _currencyHeader(CurrencyModel currency) {
    final code = currency.code;
    final name = currency.name;
    final symbol = currency.symbol;

    return Row(
      children: [
        CurrencyCodeChip(code: code),
        const SizedBox(width: 12),
        Text("$name ($symbol)"),
      ],
    );
  }
}

class _DeleteCurrencyDialog extends StatelessWidget {
  final CurrencyModel currency;
  final Function()? onDelete;

  const _DeleteCurrencyDialog({required this.currency, this.onDelete});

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
        "Delete Currency",
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppTheme.dangerColor,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Are you sure you want to delete this currency?",
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
            ),
            padding: const EdgeInsets.all(16),
            child: Text(currency.code.isNotEmpty && currency.name.isNotEmpty ? "${currency.code} - ${currency.name}" : "Currency Name"),
          ),
          const SizedBox(height: 16),
          Text(
            "This action can not be undone.",
            style: Theme.of(context).textTheme.labelLarge,
          )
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
        )
      ],
    );
  }
}
