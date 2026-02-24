import 'package:flutter/material.dart';
import 'package:nexora/models/currency_model.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:provider/provider.dart';

import '../../../providers/accounting/accounting_configuration_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/expandable_fab.dart';

class Currency extends StatefulWidget {
  const Currency({super.key});

  @override
  State<Currency> createState() => _CurrencyState();
}

class _CurrencyState extends State<Currency> {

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
      final uuid = provider.selectedCompanyUuid;
      if (uuid != null) {
        provider.fetchCurrencies();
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
          body: provider.currenciesStatus == AccountingConfigurationStatus.loading ?
            const Center(child: CircularProgressIndicator()) :
            provider.currenciesStatus == AccountingConfigurationStatus.error ?
            Center(child: Text(provider.currenciesError ?? 'Failed to load currencies')) :
            provider.currenciesStatus == AccountingConfigurationStatus.empty || currencies.isEmpty ? _noConfigView() :
            provider.currenciesStatus == AccountingConfigurationStatus.initial ? const SizedBox.shrink() :
            _buildCurrenciesView(provider.currencies),
        );
      }
    );
  }

  Widget _buildCurrenciesView(List<CurrencyModel> currencies) {
    return Padding(
      padding: const EdgeInsetsGeometry.symmetric(horizontal: 16),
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
                onFieldSubmitted: (value) {
                  // search function
                  _searchController.clear();
                }
              ),
            ),
          ),

          SliverList.separated(
            itemBuilder: (context, index) {
              final currency = currencies[index];
              return CurrencyListTile(currency: currency);
            },
            separatorBuilder: (context, index) {
              return const SizedBox(height: 8);
            },
            itemCount: currencies.length,
          )
        ],
      ),
    );
  }

  Widget _noConfigView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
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
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _openCreateModal(context),
                icon: const Icon(Icons.add),
                label: const Text('Add new currency'),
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

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        leading: Container(
          padding: const EdgeInsetsGeometry.symmetric(horizontal: 8, vertical: 2),
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            color: AppTheme.primaryColor,
          ),
          child: Text(
            currency.code,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold
            ),
          ),
        ),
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
            PopupMenuItem(
              onTap: () {},
              child: const Text("View Details"),
            ),
            PopupMenuItem(
              onTap: () {},
              child: const Text("Edit Currency"),
            ),
            PopupMenuItem(
              onTap: () {},
              child: const Text("Delete Currency"),
            ),
          ]
        ),
      ),
    );
  }
}


