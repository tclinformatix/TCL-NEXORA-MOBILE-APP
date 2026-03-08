import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/accounting/tabs/configuration.dart';
import 'package:nexora/screens/accounting/tabs/currency.dart';
import 'package:nexora/screens/accounting/tabs/fiscal_period.dart';
import 'package:nexora/screens/accounting/tabs/fiscal_year.dart';
import 'package:nexora/screens/accounting/tabs/fx_rates.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/authProviders/auth_provider.dart';
import '../../providers/permissions_provider.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';

class AccountingConfiguration extends StatefulWidget {
  const AccountingConfiguration({super.key});

  @override
  State<AccountingConfiguration> createState() => _AccountingConfigurationState();
}

class _AccountingConfigurationState extends State<AccountingConfiguration> {

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<AccountingConfigurationProvider>().fetchUtils(force: true);
      _refresh();
    });
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _checkActionPermissions({bool? forceRefresh}) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final accountingConfigurationProvider = context.read<AccountingConfigurationProvider>();

    final permissionResult = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.accountingConfiguration, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.accountingConfiguration, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.accountingConfiguration, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.accountingConfiguration, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.accountingConfiguration, PermissionAction.auditView),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    bool viewPermission = false;
    bool editPermission = false;
    bool deletePermission = false;
    bool createPermission = false;
    bool auditViewPermission = false;

    for (var result in permissionResult) {
      switch (result.action) {
        case PermissionAction.view:
          viewPermission = result.allowed;
          break;
        case PermissionAction.create:
          createPermission = result.allowed;
          break;
        case PermissionAction.update:
          editPermission = result.allowed;
          break;
        case PermissionAction.delete:
          deletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          auditViewPermission = result.allowed;
          break;
      }
    }



    accountingConfigurationProvider.setPermissions(
      viewPermission: viewPermission,
      editPermission: editPermission,
      deletePermission: deletePermission,
      createPermission: createPermission,
      auditViewPermission: auditViewPermission,
    );

    log(auditViewPermission.toString(), name: "_checkActionPermissions.auditViewPermission");
  }

  _refresh({int? tabIndex}) async {
    await _checkActionPermissions(forceRefresh: true);
    if (!mounted) return;
    final provider = context.read<AccountingConfigurationProvider>();
    String? uuid = provider.selectedCompanyUuid;
    if(provider.hasViewPermission) {
      if (tabIndex == null || tabIndex == 0) {
        if (uuid != null) {
          provider.fetchConfig(primaryKey: uuid);
        }
      }
      if (tabIndex == 1) {
        if (uuid != null) {
          provider.fetchCurrencies();
        }
      }
      if (tabIndex == 2) {
        if (uuid != null) {
          provider.fetchCurrencies();
          provider.fetchFxRates();
        }
      }
      if (tabIndex == 3) {
        if (uuid != null) {
          provider.fetchFiscalYears();
        }
      }
      if (tabIndex == 4) {
        if (uuid != null) {
          provider.fetchFiscalPeriods();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      currentRoute: AppRoutes.accountingConfiguration,
      endDrawer: _buildFilters(),
      child: DefaultTabController(
        length: 5,
        child: Consumer<AccountingConfigurationProvider>(
          builder: (context, provider, _) {
            return NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) =>[
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Accounting Configuration',
                  actions: [
                    if (DefaultTabController.of(context).index == 0 && provider.configStatus == AccountingConfigurationStatus.loading)...[
                      const CircularProgressIndicator(),
                    ]
                    else if (DefaultTabController.of(context).index == 1 && provider.currenciesStatus == AccountingConfigurationStatus.loading)...[
                      const CircularProgressIndicator(),
                    ]
                    else if (DefaultTabController.of(context).index == 2 && provider.fxRatesStatus == AccountingConfigurationStatus.loading)...[
                      const CircularProgressIndicator(),
                    ]
                    else if (DefaultTabController.of(context).index == 3 && provider.fiscalYearsStatus == AccountingConfigurationStatus.loading)...[
                      const CircularProgressIndicator(),
                    ]
                    else if (DefaultTabController.of(context).index == 2 && provider.fiscalPeriodsStatus == AccountingConfigurationStatus.loading)...[
                      const CircularProgressIndicator(),
                    ]
                    else...[
                      IconButton(
                          tooltip: 'Refresh',
                          onPressed: () {
                            final tabIndex = DefaultTabController.of(context).index;
                            _refresh(tabIndex: tabIndex);
                          },
                          icon: const Icon(Icons.refresh_rounded,)
                      ),
                    ],

                    IconButton(
                      tooltip: 'Accounting Config Filters',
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
              body: TabBarView(
                children: [
                  Configuration(refresh: () => _refresh(tabIndex: 0),),
                  Currency(refresh: () => _refresh(tabIndex: 1),),
                  FxRates(refresh: () => _refresh(tabIndex: 2),),
                  FiscalYear(refresh: () => _refresh(tabIndex: 3),),
                  FiscalPeriod(refresh: () => _refresh(tabIndex: 4),)
                ],
              ),
            );
          }
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<AccountingConfigurationProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies
              .map((e) => e.name)
              .where((e) => e.isNotEmpty)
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
                              const Expanded(child: Text("Select Company")),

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

                  provider.utilsStatus == AccountingConfigurationStatus.loading ?
                  const FiltersListSkeletonLoader(itemCount: 1) :
                  provider.utilsStatus == AccountingConfigurationStatus.error ?
                  OutlinedErrorCard(
                    title: 'Filter Data Error',
                    message: provider.utilsError ?? 'Failed to load company filter data',
                    isExpanded: true,
                  ) :
                  SearchFilterDropdown(
                    isDense: false,
                    label: 'Company',
                    icon: Icons.apartment_rounded,
                    width: filterWidth,
                    defaultValue: 'All Companies',
                    selectedValue: provider.selectedCompany?.name,
                    values: companyValues,
                    onChanged: (value) {
                      if (value == null || value == 'All Companies') {
                        provider.selectCompany(null);
                        return;
                      }

                      final matches = provider.companies.where((c) => c.name == value).toList();
                      provider.selectCompany(matches.isEmpty ? null : matches.first.id);
                    },
                  ),

                  const Divider(height: 40,),

                  if(provider.selectedCompanyUuid != null)...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.selectCompany(null);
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


