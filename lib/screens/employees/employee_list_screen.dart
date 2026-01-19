import 'package:flutter/material.dart';
import 'package:nexora/widgets/general/custom_expansion_panel.dart';
import 'package:provider/provider.dart';

import '../../models/employee_basic_model.dart';
import '../../providers/employee_provider.dart';
import '../../routes/app_routes.dart';
import '../../widgets/forms/text_form_field.dart';
import '../app_shell.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  final TextEditingController _searchController = TextEditingController();

  bool isFiltersExpanded = false;
  MenuController menuController = MenuController();

  ExpansibleController filtersMenuController = ExpansibleController();

  CustomExpansionPanelController customFiltersMenuController = CustomExpansionPanelController();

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
    super.dispose();
  }

  List<EmployeeBasic> _filtered(List<EmployeeBasic> employees) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return employees;

    return employees.where((e) {
      return e.employeeId.toLowerCase().contains(q) || e.fullName.toLowerCase().contains(q);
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
          onPressed: () {},
          icon: const Icon(Icons.person_add_alt_rounded),
          tooltip: 'Add Employee',
        ),

        // IconButton(
        //   onPressed: () {},
        //   icon: const Icon(Icons.more_vert_rounded),
        //   tooltip: 'More',
        // ),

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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomExpansionPanel(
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
                    customFiltersMenuController.toggle();
                  },
                  icon: const Icon(Icons.filter_alt_rounded),
                  tooltip: 'Search Filters',
                ),
              ),
              body: _buildFilters(),
              controller: customFiltersMenuController,
            ),
            const SizedBox(height: 12,),

            // ExpansionTile(
            //   title: textFormField(
            //     context: context,
            //     hint: "Search Employees...",
            //     prefixIcon: const Icon(Icons.search),
            //     controller: _searchController,
            //     suffix: _searchController.text.isNotEmpty ? IconButton(
            //       onPressed: _searchController.clear,
            //       icon: const Icon(Icons.clear),
            //       tooltip: 'Clear search',
            //     ) : null,
            //     // suffixIcon: IconButton(
            //     //   onPressed: () {
            //     //
            //     //   },
            //     //   icon: const Icon(Icons.filter_alt_rounded),
            //     //   tooltip: 'Search Filters',
            //     // ),
            //   ),
            //   controller: filtersMenuController,
            //   tilePadding: EdgeInsets.zero,
            //   trailing: const Icon(Icons.filter_alt_rounded),
            //   children: [
            //     _buildFilters(),
            //   ],
            //
            // ),
            //
            // const SizedBox(height: 24,),

            Expanded(
              child: Consumer<EmployeeProvider>(
                builder: (context, provider, _) {
                  if (provider.status == EmployeeListStatus.loading || provider.status == EmployeeListStatus.initial) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (provider.status == EmployeeListStatus.error) {
                    return Center(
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
                    );
                  }

                  final employees = _filtered(provider.employees);

                  if (employees.isEmpty) {
                    return const Center(child: Text('No employees found'));
                  }

                  return RefreshIndicator(
                    onRefresh: () => context.read<EmployeeProvider>().fetchAllEmployees(force: true),
                    child: ListView.separated(
                      itemCount: employees.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _EmployeeCard(employee: employees[index]);
                      },
                    ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Search Filters", style: Theme.of(context).textTheme.bodySmall,),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text("Company", style: Theme.of(context).textTheme.labelLarge,),
        ),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodySmall,
          initialValue: 'All Companies',
          items: const [
            DropdownMenuItem(value: 'All Companies', child: Text('All Companies')),
          ],
          onChanged: (_) {},
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.zero,
            prefixIcon: Icon(Icons.apartment_outlined),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text("Locations", style: Theme.of(context).textTheme.labelLarge,),
        ),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodySmall,
          initialValue: 'All Locations',
          items: const [
            DropdownMenuItem(value: 'All Locations', child: Text('All Locations')),
          ],
          onChanged: (_) {},
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.zero,
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text("Departments", style: Theme.of(context).textTheme.labelLarge,),
        ),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodySmall,
          initialValue: 'All Departments',
          items: const [
            DropdownMenuItem(value: 'All Departments', child: Text('All Departments')),
          ],
          onChanged: (_) {},
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.zero,
            prefixIcon: Icon(Icons.account_tree_outlined),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text("Designations", style: Theme.of(context).textTheme.labelLarge,),
        ),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodySmall,
          initialValue: 'All Designations',
          items: const [
            DropdownMenuItem(value: 'All Designations', child: Text('All Designations')),
          ],
          onChanged: (_) {},
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.zero,
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text("Status", style: Theme.of(context).textTheme.labelLarge,),
        ),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodySmall,
          initialValue: 'Status',
          items: const [
            DropdownMenuItem(value: 'Status', child: Text('Status')),
          ],
          onChanged: (_) {},
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.zero,
            prefixIcon: Icon(Icons.tune_outlined),
          ),
        ),
      ],
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final EmployeeBasic employee;

  const _EmployeeCard({required this.employee});

  @override
  Widget build(BuildContext context) {
    final status = (employee.status ?? '').trim();
    final statusText = status.isEmpty ? 'N/A' : status;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              child: Text(employee.initials.isEmpty ? 'E' : employee.initials),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          employee.fullName,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      _StatusChip(text: statusText),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    employee.employeeId,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _InfoPill(label: 'Designation', value: employee.designation?.toString() ?? 'N/A'),
                      _InfoPill(label: 'Department', value: employee.department?.toString() ?? 'N/A'),
                      _InfoPill(label: 'Company', value: employee.company?.toString() ?? 'N/A'),
                      _InfoPill(label: 'Location', value: employee.workingLocation?.toString() ?? 'N/A'),
                      _InfoPill(label: 'Joining', value: employee.joiningDate ?? 'N/A'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String text;

  const _StatusChip({required this.text});

  @override
  Widget build(BuildContext context) {
    final lower = text.toLowerCase();
    Color? bg;

    if (lower == 'active') bg = Colors.green.withAlpha(50);
    if (lower == 'inactive') bg = Colors.red.withAlpha(50);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg ?? Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge,
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final String label;
  final String value;

  const _InfoPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodySmall,
          children: [
            TextSpan(text: '$label: '),
            TextSpan(
              text: value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
