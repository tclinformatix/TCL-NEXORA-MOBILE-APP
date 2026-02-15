import 'package:flutter/material.dart';
import 'package:nexora/models/company_model.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/accounting/tabs/configuration.dart';
import 'package:nexora/screens/accounting/tabs/currency.dart';
import 'package:nexora/screens/accounting/tabs/fiscal_period.dart';
import 'package:nexora/screens/accounting/tabs/fiscal_year.dart';
import 'package:nexora/screens/accounting/tabs/fx_rates.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/cards/outlined_error_card.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import 'package:provider/provider.dart';

import '../../providers/businessCompanyProviders/business_company_provider.dart';
import '../../utils/filter_util_methods.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';

class AccountingConfiguration extends StatefulWidget {
  const AccountingConfiguration({super.key});

  @override
  State<AccountingConfiguration> createState() => _AccountingConfigurationState();
}

class _AccountingConfigurationState extends State<AccountingConfiguration> {
  int? _selectedCompanyId;

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BusinessCompanyProvider>().fetchAllFilterData(force: true);
    });
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      currentRoute: AppRoutes.accountingConfiguration,
      endDrawer: _buildFilters(),
      child: DefaultTabController(
        length: 5,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) =>[
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Accounting Configuration',
              actions: [
                IconButton(
                    onPressed: () {
                      Scaffold.of(context).openEndDrawer();
                    },
                    icon: const Icon(Icons.filter_alt_rounded,)
                ),
              ],
              appBarBottomWidget: const PreferredSize(
                preferredSize: Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    TabHeader(title: "Configuration", icon: Icons.settings),
                    TabHeader(title: "Currency", icon: Icons.attach_money_rounded),
                    TabHeader(title: "FX Rates", icon: Icons.currency_exchange),
                    TabHeader(title: "Fiscal Year", icon: Icons.calendar_month_outlined),
                    TabHeader(title: "Fiscal Period", icon: Icons.calendar_today_outlined),
                  ]
                ),
              ),
            ),
          ],
          body: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: TabBarView(
              children: [
                Configuration(),
                Currency(),
                FxRates(),
                FiscalYear(),
                FiscalPeriod()
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<BusinessCompanyProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight,
                maxWidth: filterWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawerHeader(
                    padding: const EdgeInsetsGeometry.only(top: 30),
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Expanded(child: Text("Search Filters")),

                              IconButton(
                                onPressed: () {
                                  Scaffold.of(context).closeEndDrawer();
                                },
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),

                      ],
                    ),
                  ),
                  provider.status == BusinessCompanyDataStatus.loading ?
                  const FiltersListSkeletonLoader(itemCount: 1) :
                  provider.status == BusinessCompanyDataStatus.error ?
                  OutlinedErrorCard(
                    title: 'Filter Data Error',
                    message: provider.errorMessage ?? 'Failed to load filter data',
                    isExpanded: true,
                  ) :
                  SearchFilterDropdown(
                    label: 'Company',
                    icon: Icons.apartment_rounded,
                    width: filterWidth,
                    defaultValue: 'All Companies',
                    selectedValue: _selectedCompanyId == null
                        ? null
                        : FilterUtilityMethods.companyNameById(provider.companies, _selectedCompanyId),
                    values: companyValues,
                    onChanged: (value) {
                      setState(() {
                        if (value == null || value == 'All Companies') {
                          _selectedCompanyId = null;
                          return;
                        }
                        final matches = provider.companies.where((c) => c.name == value).toList();
                        _selectedCompanyId = matches.isEmpty ? null : matches.first.id;
                      });
                    },
                  ),
                  const Divider(height: 40,),

                  if(_selectedCompanyId != null)...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _selectedCompanyId = null;
                          });
                        },
                        child: const Text('Clear All'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }
        );
      }
    );
  }
}

class TabHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const TabHeader({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(title),
        ],
      ),
    );
  }
}


