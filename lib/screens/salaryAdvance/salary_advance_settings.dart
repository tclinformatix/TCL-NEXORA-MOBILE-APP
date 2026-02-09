import 'package:flutter/material.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:provider/provider.dart';

import '../../models/company_model.dart';
import '../../providers/businessCompanyProviders/business_company_provider.dart';
import '../../utils/filter_util_methods.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/forms/text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';

class SalaryAdvanceSettings extends StatefulWidget {
  const SalaryAdvanceSettings({super.key});

  @override
  State<SalaryAdvanceSettings> createState() => _SalaryAdvanceSettingsState();
}

class _SalaryAdvanceSettingsState extends State<SalaryAdvanceSettings> {

  final TextEditingController _searchController = TextEditingController();
  int? _selectedCompanyId;

  @override
  void initState() {
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
        currentRoute: AppRoutes.salaryAdvanceSettings,
        endDrawer: _buildFilters(),
        child: Builder(
          builder: (context) {
            return CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  title: 'Salary Advance Settings',
                  actions: [
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.add_circle_outline_rounded)
                    ),
                  ],
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                      child: textFormField(
                        context: context,
                        hint: "Search by Company or Policy...",
                        prefixIcon: const Icon(Icons.search),
                        controller: _searchController,
                        suffix: _searchController.text.isNotEmpty ? IconButton(
                          onPressed: _searchController.clear,
                          icon: const Icon(Icons.clear),
                          tooltip: 'Clear search',
                        ) : null,
                        suffixIcon: IconButton(
                          onPressed: () {
                            Scaffold.of(context).openEndDrawer();
                          },
                          color: _selectedCompanyId != null ? Colors.red : null,
                          icon: const Icon(Icons.filter_alt_rounded),
                          tooltip: 'Search Filters',
                        ),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        InfoCard(),
                        SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                const SliverFillRemaining(
                  hasScrollBody: false,
                  fillOverscroll: true,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: NoSettingsFound(),
                  ),
                ),

                // SliverPadding(
                //   padding: const EdgeInsets.symmetric(horizontal: 16),
                //   sliver: SliverList(
                //     delegate: SliverChildListDelegate(
                //       [
                //
                //         const NoSettingsFound(),
                //       ]
                //     ),
                //   ),
                // ),
              ],
            );
          }
        )
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
        builder: (context, constraints) {
          double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
          return Selector<BusinessCompanyProvider, List<CompanyModel>>(
              selector: (context, provider) => provider.companies,
              builder: (context, allCompanies, _) {
                final companyValues = allCompanies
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
                      SearchFilterDropdown(
                        label: 'Company',
                        icon: Icons.apartment_rounded,
                        width: filterWidth,
                        defaultValue: 'All Companies',
                        selectedValue: _selectedCompanyId == null
                            ? null
                            : FilterUtilityMethods.companyNameById(allCompanies, _selectedCompanyId),
                        values: companyValues,
                        onChanged: (value) {
                          setState(() {
                            if (value == null || value == 'All Companies') {
                              _selectedCompanyId = null;
                              return;
                            }
                            final matches = allCompanies.where((c) => c.name == value).toList();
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

class InfoCard extends StatelessWidget {
  const InfoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.teal.withAlpha(50),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 20, color: Colors.teal.shade200),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              "Configure salary advance policies and approval workflow settings for each company.",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).brightness == Brightness.dark ? Colors.teal.shade200 : Colors.teal.shade800,
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        ],
      ),
    );
  }
}

class NoSettingsFound extends StatelessWidget {
  const NoSettingsFound({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.settings_suggest_outlined, size: 100, color: Colors.grey.withAlpha(120)),
          const SizedBox(height: 16),
          Text(
            'No settings found',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            'Configure salary advance settings for your companies.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {},
            child: const Text('Add Settings'),
          ),
        ],
      ),
    );
  }
}






