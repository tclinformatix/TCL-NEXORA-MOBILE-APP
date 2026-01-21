import 'package:flutter/material.dart';
import 'package:nexora/widgets/general/custom_expansion_panel.dart';
import 'package:provider/provider.dart';
import '../../models/employee_model.dart';
import '../../providers/employee_provider.dart';
import '../../routes/app_routes.dart';
import '../../widgets/cards/employee_card.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/forms/text_form_field.dart';
import '../app_shell.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  final TextEditingController _searchController = TextEditingController();

  CustomExpansionPanelController filtersMenuController = CustomExpansionPanelController();

  List<String> employeeStatus = [
    "Active",
    "Inactive",
    "Terminated",
    "Resigned"
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EmployeeProvider>().fetchAllEmployees();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    filtersMenuController.dispose();
    super.dispose();
  }

  List<EmployeeModel> _filtered(List<EmployeeModel> employees) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return employees;

    return employees.where((e) {
      return e.employeeId.toLowerCase().contains(q) ||
          (e.fullName != null && e.fullName!.toLowerCase().contains(q)) ||
          ([e.firstName, e.middleName, e.lastName].where((e) => e != null && e.isNotEmpty).join(' ').toLowerCase().contains(q)) ||
          ([e.firstName, e.lastName].where((e) => e != null && e.isNotEmpty).join(' ').toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      currentRoute: AppRoutes.employeesEmployeeList,
      title: 'Employee List',
      actions: [
        IconButton(
          onPressed: () {},
          icon: const Icon(Icons.analytics_rounded),
          tooltip: 'Analytics',
        ),

        IconButton(
          onPressed: () {
            Navigator.pushNamed(context, AppRoutes.employeesAddEmployee);
          },
          icon: const Icon(Icons.person_add_alt_rounded),
          tooltip: 'Add Employee',
        ),

        PopupMenuButton(
          position: PopupMenuPosition.under,
          tooltip: 'More',
          itemBuilder: (context) {
            return [
              PopupMenuItem(
                onTap: () {},
                child: const ListTile(
                  leading: Icon(Icons.file_upload_outlined),
                  title: Text('Export'),
                ),
              ),
              PopupMenuItem(
                onTap: () {},
                child: const ExpansionTile(
                  leading: Icon(Icons.grid_view_rounded),
                  childrenPadding: EdgeInsets.only(left: 12),
                  title: Text('Bulk Operations'),
                  children: [
                    ListTile(
                      leading: Icon(Icons.person_add_alt_rounded),
                      title: Text("Bulk Add Employees"),
                    ),
                    ListTile(
                      leading: Icon(Icons.contact_emergency_rounded),
                      title: Text("Bulk Add Personal Info"),
                    ),
                    ListTile(
                      leading: Icon(Icons.phone),
                      title: Text("Bulk Add Contact Info"),
                    ),
                    ListTile(
                      leading: Icon(Icons.attach_money_rounded),
                      title: Text("Bulk Add Bank Info"),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),

      ],
      child: RefreshIndicator(
        onRefresh: () => context.read<EmployeeProvider>().fetchAllEmployees(force: true),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: SliverFloatingHeader(
                snapMode: FloatingHeaderSnapMode.overlay,
                child: CustomExpansionPanel(
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  padding: const EdgeInsets.only(bottom: 5),
                  header: textFormField(
                    context: context,
                    hint: "Search Employees...",
                    prefixIcon: const Icon(Icons.search),
                    controller: _searchController,
                    suffix: _searchController.text.isNotEmpty ? IconButton(
                      onPressed: _searchController.clear,
                      icon: const Icon(Icons.clear),
                      tooltip: 'Clear search',
                    ) : null,
                    suffixIcon: IconButton(
                      onPressed: () {
                        filtersMenuController.toggle();
                      },
                      icon: const Icon(Icons.filter_alt_rounded),
                      tooltip: 'Search Filters',
                    ),
                  ),
                  body: _buildFilters(),
                  controller: filtersMenuController,
                )
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: Consumer<EmployeeProvider>(
                builder: (context, provider, _) {
                  if (provider.status == EmployeeListStatus.loading || provider.status == EmployeeListStatus.initial) {
                    return const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator())
                    );
                  }
              
                  if (provider.status == EmployeeListStatus.error) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(provider.errorMessage ?? 'Failed to load employees'),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () => context.read<EmployeeProvider>().fetchAllEmployees(force: true),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
              
                  final employees = _filtered(provider.employees);
              
                  if (employees.isEmpty) {
                    return const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: Text('No employees found'))
                    );
                  }
              
                  return SliverList.separated(
                    itemCount: employees.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 5),
                    itemBuilder: (context, index) {
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          int? actionButtonCount;
                          if (constraints.maxWidth < 300) {
                            actionButtonCount = 2;
                          }
                          if (constraints.maxWidth > 300 && constraints.maxWidth <= 400) {
                            actionButtonCount = 3;
                          }
                          else if (constraints.maxWidth > 400 && constraints.maxWidth <= 600) {
                            actionButtonCount = 4;
                          }
                          return EmployeeCard(
                            context: context,
                            employee: employees[index],
                            actionButtonCount: actionButtonCount,
                          );
                        }
                      );
                    },
                  );
                },
              ),
            ),

          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<EmployeeProvider>(
          builder: (context, employeeProvider, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text("Search Filters", style: Theme.of(context).textTheme.bodySmall,)),
                    IconButton(
                      onPressed: () {
                        filtersMenuController.collapse();
                      },
                      icon: const Icon(Icons.keyboard_arrow_up_rounded),
                      tooltip: 'Close Search Filters',
                    ),
                  ],
                ),
                // const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.start,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  children: [
                    SearchFilterDropdown(
                      label: 'Company',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'All Companies',
                      onChanged: (_) {},
                    ),
                    SearchFilterDropdown(
                      label: 'Location',
                      icon: Icons.location_on_rounded,
                      width: filterWidth,
                      defaultValue: 'All Locations',
                      onChanged: (_) {},
                    ),
                    SearchFilterDropdown(
                      label: 'Department',
                      icon: Icons.account_tree_rounded,
                      width: filterWidth,
                      defaultValue: 'All Departments',
                      onChanged: (_) {},
                    ),
                    SearchFilterDropdown(
                      label: 'Designation',
                      icon: Icons.badge_rounded,
                      width: filterWidth,
                      defaultValue: 'All Designations',
                      onChanged: (_) {},
                    ),
                    SearchFilterDropdown(
                      label: 'Status',
                      icon: Icons.tune_rounded,
                      width: filterWidth,
                      defaultValue: 'Status',
                      values: employeeStatus,
                      onChanged: (_) {},
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider()
              ],
            );
          }
        );
      }
    );
  }
}

