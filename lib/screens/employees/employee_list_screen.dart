import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:nexora/utils/custom_debug_print.dart';
import 'package:nexora/widgets/general/custom_expansion_panel.dart';
import 'package:provider/provider.dart';

import '../../models/employee_model.dart';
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
    super.dispose();
  }

  List<EmployeeModel> _filtered(List<EmployeeModel> employees) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return employees;

    return employees.where((e) {
      return e.employeeId.toLowerCase().contains(q) ||
          (e.fullName != null && e.fullName!.toLowerCase().contains(q)) ||
          ([e.firstName, e.middleName, e.lastName].where((e) => e != null && e.isNotEmpty).join(' ').toLowerCase().contains(q)) ||
          ([e.firstName, e.lastName].where((e) => e != null && e.isNotEmpty).join(' ').toLowerCase().contains(q)) ||
          (e.firstName != null && e.firstName!.toLowerCase().contains(q)) ||
          (e.middleName != null && e.middleName!.toLowerCase().contains(q)) ||
          (e.lastName != null && e.lastName!.toLowerCase().contains(q));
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
                    filtersMenuController.toggle();
                  },
                  icon: const Icon(Icons.filter_alt_rounded),
                  tooltip: 'Search Filters',
                ),
              ),
              body: _buildFilters(),
              controller: filtersMenuController,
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
                      separatorBuilder: (_, __) => const SizedBox(height: 5),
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
        SearchFilter(
          label: 'Company',
          icon: Icons.apartment_rounded,
          defaultValue: 'All Companies',
          onChanged: (_) {},
        ),
        const SizedBox(height: 10),
        SearchFilter(
          label: 'Location',
          icon: Icons.location_on_rounded,
          defaultValue: 'All Locations',
          onChanged: (_) {},
        ),
        const SizedBox(height: 10),
        SearchFilter(
          label: 'Department',
          icon: Icons.account_tree_rounded,
          defaultValue: 'All Departments',
          onChanged: (_) {},
        ),
        const SizedBox(height: 10),
        SearchFilter(
          label: 'Designation',
          icon: Icons.badge_rounded,
          defaultValue: 'All Designations',
          onChanged: (_) {},
        ),
        const SizedBox(height: 10),
        SearchFilter(
          label: 'Status',
          icon: Icons.tune_rounded,
          defaultValue: 'Status',
          values: employeeStatus,
          onChanged: (_) {},
        ),
        const SizedBox(height: 10),
        const Divider()
      ],
    );
  }
}

class SearchFilter extends StatelessWidget{
  final String label;
  final IconData icon;
  final String defaultValue;
  final List<String>? values;
  final void Function(String?) onChanged;

  const SearchFilter({
    super.key,
    required this.label,
    required this.icon,
    required this.defaultValue,
    this.values,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(label, style: Theme.of(context).textTheme.labelLarge,),
        ),
        DropdownButtonFormField2<String>(
          style: Theme.of(context).textTheme.bodySmall,
          value: defaultValue,
          items: [
            DropdownMenuItem(value: defaultValue, child: Text(defaultValue)),

            if(values != null && values!.isNotEmpty)...[
              for(String value in values!)...[
                DropdownMenuItem(value: value, child: Text(value)),
              ]
            ]
          ],
          onChanged: onChanged,
          decoration: InputDecoration(
            contentPadding: EdgeInsets.zero,
            prefixIcon: Icon(icon),
          ),
        ),
      ],
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final EmployeeModel employee;

  const _EmployeeCard({required this.employee});

  @override
  Widget build(BuildContext context) {
    final status = (employee.status ?? '').trim();
    final statusText = status.isEmpty ? 'N/A' : status;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  child: employee.photoUrl != null ?
                  CachedNetworkImage(
                    imageUrl: employee.photoUrl!,
                    placeholder: (context, url) => const CircularProgressIndicator(),
                    errorWidget: (context, url, error) {
                      return Text(
                        employee.initials.isEmpty ? 'E' : employee.initials,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600
                        ),
                      );
                    },
                  ) :
                  Text(
                    employee.initials.isEmpty ? 'E' : employee.initials,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "ID: ${employee.employeeId}",
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      Text(
                        employee.fullName ??
                            [employee.firstName, employee.middleName, employee.lastName]
                                .where((e) => e != null && e.isNotEmpty)
                                .join(' ').trim(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600
                        ),
                      ),
                      // const SizedBox(height: 4),
                      Text(
                        employee.designationName ?? 'N/A',
                        style: Theme.of(context).textTheme.labelLarge,
                      )
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                _StatusChip(status: statusText),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _InfoPill(label: 'Department', value: employee.departmentName?.toString() ?? 'N/A'),
                _InfoPill(label: 'Company', value: employee.companyName?.toString() ?? 'N/A'),
                _InfoPill(label: 'Location', value: employee.workingLocationName?.toString() ?? 'N/A'),
                _InfoPill(label: 'Joining', value: employee.joiningDate ?? 'N/A'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});



  @override
  Widget build(BuildContext context) {
    final lower = status.toLowerCase();
    Color? bg = EmployeeModel.statusColors[status];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg ?? Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
