import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fxrate_form_modal.dart';
import 'package:nexora/models/accounting_config_fxrate_model.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';
import 'package:nexora/widgets/general/title_value_text.dart';
import 'package:provider/provider.dart';

import '../../../providers/accounting/accounting_configuration_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/text_form_field.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';

class FxRates extends StatefulWidget {
  const FxRates({super.key});

  @override
  State<FxRates> createState() => _FxRatesState();
}

class _FxRatesState extends State<FxRates> {

  final TextEditingController _searchController = TextEditingController();


  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AccountingConfigurationProvider>();
      final selectedCompanyUuid = provider.selectedCompanyUuid;
      if (selectedCompanyUuid != null) {
        provider.fetchCurrencies();
        provider.fetchFxRates();
      }
    });
  }

  Future<void> _openCreateModal(BuildContext context) async {
  }

  @override
  Widget build(BuildContext context) {
    final currencies = context.select((AccountingConfigurationProvider provider) => provider.currencies);

    return Consumer<AccountingConfigurationProvider>(
        builder: (context, provider, _) {
          return Scaffold(
            floatingActionButton: provider.currenciesError != null ?
            ExpandableFab(
              distance: 112,
              children: [
                ActionButton(
                  onPressed: () {},
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                ),
                ActionButton(
                  onPressed: () => _openCreateModal(
                    context,
                  ),
                  icon: Icons.add_rounded,
                  color: AppTheme.primaryColor,
                ),
              ],
            ) :
            FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () => _openCreateModal(context),
              child: const Icon(Icons.add_rounded),
            ),
            body: provider.fxRatesStatus == AccountingConfigurationStatus.loading ?
            const AccountingConfigCurrencySkeletonLoader() :
            provider.fxRatesStatus == AccountingConfigurationStatus.error ?
            Center(child: Text(provider.currenciesError ?? 'Failed to load currencies')) :
            provider.fxRatesStatus == AccountingConfigurationStatus.empty || currencies.isEmpty ? _noConfigView() :
            provider.fxRatesStatus == AccountingConfigurationStatus.initial ? const SizedBox.shrink() :
            // _noConfigView(),
            _buildFxRatesView(provider.fxRates),
          );
        }
    );
  }

  Widget _buildFxRatesView(List<FxRateModel> fxRates) {

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            sliver: SliverToBoxAdapter(
              child: textFormField(
                context: context,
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

          if (fxRates.isEmpty && _searchController.text.isNotEmpty)...[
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
            ),
          ]
          else...[
            SliverList.separated(
              itemBuilder: (context, index) {
                final fxRate = fxRates[index];
                return FxRateListTile(fxRate: fxRate);
              },
              separatorBuilder: (context, index) {
                return const SizedBox(height: 8);
              },
              itemCount: fxRates.length,
            ),
          ],
        ],
      ),
    );
  }

  Widget _noConfigView() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (context.read<AccountingConfigurationProvider>().currencies.length < 2)...[
            const OutlinedInfoCard(
              icon: Icons.warning_amber_rounded,
              message: "You need at least 2 currencies to create FX rates. Please add currencies first.",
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
                      onPressed: () => _openCreateModal(context),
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
  const FxRateListTile({super.key, required this.fxRate});

  Future<void> _openEditModal(BuildContext context, {required FxRateModel existing}) async {
    final FxRateModel? result = await showModalBottomSheet<FxRateModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AccountingConfigurationFxRateFormModal(
        mode: AccountingConfigurationFxRateFormMode.edit,
        initialFxRate: existing,
      ),
    );

    if (result == null || !context.mounted) return;
    // update fxrate
  }

  void _openViewModal(BuildContext context, {required FxRateModel existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AccountingConfigurationFxRateFormModal(
        mode: AccountingConfigurationFxRateFormMode.view,
        initialFxRate: existing,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Row(
          children: [
            _currencyCodeBadge(code: fxRate.fromCurrencyCode),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_right_alt_rounded),
            const SizedBox(width: 4),
            _currencyCodeBadge(code: fxRate.toCurrencyCode),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            TitleValueText(
              title: "Exchange Rate: ",
              value: fxRate.rate,
            ),
            TitleValueText(
              title: "Date: ",
              value: DateFormat('dd-MM-yyyy').format(fxRate.date),
            ),
          ],
        ),
        trailing: PopupMenuButton(
          padding: EdgeInsets.zero,
          itemBuilder: (context) => [
            PopupMenuItem(
              onTap: () => _openViewModal(context, existing: fxRate),
              child: const Text("View Details"),
            ),
            PopupMenuItem(
              onTap: () => _openEditModal(context, existing: fxRate),
              child: const Text("Edit FX Rate"),
            ),
            PopupMenuItem(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => _DeleteFxRateDialog(
                    fxRate: fxRate,
                    onDelete: () async {
                      // delete fxrate
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    },
                  ),
                );
              },
              child: const Text("Delete FX Rate"),
            ),
          ]
        ),
      ),
    );
  }
}

class _currencyCodeBadge extends StatelessWidget {
  final String code;
  const _currencyCodeBadge({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        color: AppTheme.primaryColor,
      ),
      child: Text(
        code,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold
        ),
      ),
    );
  }
}

class _DeleteFxRateDialog extends StatelessWidget {
  final FxRateModel fxRate;
  final Function()? onDelete;

  const _DeleteFxRateDialog({super.key, required this.fxRate, this.onDelete});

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
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppTheme.dangerColor,
        ),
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
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
            ),
            padding: const EdgeInsets.all(16),
            child: Text("${fxRate.fromCurrencyCode}/${fxRate.toCurrencyCode}"),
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

