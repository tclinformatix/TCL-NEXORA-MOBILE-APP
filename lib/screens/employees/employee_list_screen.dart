
import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/bulk_add_bank_information_modal.dart';
import 'package:nexora/modals/employees/employeeList/bulk_add_contact_information_modal.dart';
import 'package:nexora/modals/employees/employeeList/bulk_add_employees_modal.dart';
import 'package:nexora/modals/employees/employeeList/employee_list_analytics_modal.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/utils/filter_util_methods.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/loaders/skeleton/employee_list_skeleton_loader.dart';
import 'package:provider/provider.dart';
import '../../modals/employees/employeeList/bulk_add_personal_information_modal.dart';
import '../../modals/employees/employeeList/employee_export_data_modal.dart';
import '../../models/employee_model.dart';
import '../../models/permission_models.dart';
import '../../providers/authProviders/auth_provider.dart';
import '../../providers/businessCompanyProviders/business_company_provider.dart';
import '../../providers/employeeProviders/employee_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/employee_card.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../app_shell.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  final TextEditingController _searchController = TextEditingController();

  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  int? _selectedDesignationId;
  String? _selectedStatus;

  // List<String> employeeStatus = [
  //   "Active",
  //   "Inactive",
  //   "Terminated",
  //   "Resigned"
  // ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkActionPermissions();
      context.read<EmployeeProvider>().fetchAllEmployees();
      context.read<BusinessCompanyProvider>().fetchAllFilterData(force: true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _checkActionPermissions({bool? forceRefresh}) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final employeeProvider = context.read<EmployeeProvider>();

    final permissionResult = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.analysis),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.export),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.excelExport),
        PermissionCheckRequest(PermissionFeature.employeeList, PermissionAction.createHRMUser),
      ],
      userId: permissionProvider.loadedUserId ?? context.select((AuthProvider auth) => auth.currentUser!.username),
      forceRefresh: forceRefresh ?? false,
    );

    bool viewPermission = false;
    bool editPermission = false;
    bool deletePermission = false;
    bool createPermission = false;
    bool exportPermission = false;
    bool excelExportPermission = false;
    bool analysisPermission = false;
    bool createHrmUsePermission = false;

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
        case PermissionAction.export:
          exportPermission = result.allowed;
          break;
        case PermissionAction.excelExport:
          excelExportPermission = result.allowed;
          break;
        case PermissionAction.analysis:
          analysisPermission = result.allowed;
          break;
        case PermissionAction.createHRMUser:
          createHrmUsePermission = result.allowed;
          break;
      }
    }

    employeeProvider.setPermissions(
      viewPermission: viewPermission,
      editPermission: editPermission,
      deletePermission: deletePermission,
      createPermission: createPermission,
      exportPermission: exportPermission,
      excelExportPermission: excelExportPermission,
      analysisPermission: analysisPermission,
      createHrmUsePermission: createHrmUsePermission,
    );
  }

  List<EmployeeModel> _filtered(List<EmployeeModel> employees) {
    final q = _searchController.text.trim().toLowerCase();

    return employees.where((e) {
      if (_selectedCompanyId != null && e.company != _selectedCompanyId) return false;
      if (_selectedLocationId != null && e.workingLocation != _selectedLocationId) return false;
      if (_selectedDepartmentId != null && e.department != _selectedDepartmentId) return false;
      if (_selectedDesignationId != null && e.designation != _selectedDesignationId) return false;
      if (_selectedStatus != null && (e.status ?? '').toLowerCase() != _selectedStatus!.toLowerCase()) return false;

      if (q.isEmpty) return true;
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
      endDrawer: context.select<EmployeeProvider, bool>((p) => p.hasViewPermission) ? _buildFilters() : null,
      child: Consumer<PermissionsProvider>(
        builder: (context, permissionsProvider, _) {
          return RefreshIndicator(
            onRefresh: () async {
              await _checkActionPermissions(forceRefresh: true);
              if(!context.mounted) return;
              return context.read<EmployeeProvider>().fetchAllEmployees(force: true);
            },
            child: CustomScrollView(
              slivers: [
                Consumer<EmployeeProvider>(
                  builder: (context, employeeProvider, _) {
                    return CustomSliverAppBar(
                      title: 'Employee List',
                      actions: [
                        if (employeeProvider.hasAnalysisPermission)...[
                          IconButton(
                            onPressed: () {
                              showModalBottomSheet(
                                isScrollControlled: true,
                                useSafeArea: true,
                                context: context,
                                requestFocus: false,
                                builder: (context) {
                                  return const EmployeeListAnalyticsModal();
                                },
                              );
                            },
                            icon: const Icon(Icons.analytics_rounded),
                            tooltip: 'Analytics',
                          ),
                        ],


                        if (employeeProvider.hasCreatePermission)...[
                          IconButton(
                            onPressed: () {
                              Navigator.pushNamed(context, AppRoutes.employeesAddEmployee);
                            },
                            icon: const Icon(Icons.person_add_alt_rounded),
                            tooltip: 'Add Employee',
                          ),
                        ],

                        if (employeeProvider.hasCreatePermission || employeeProvider.hasExportPermission)...[
                          PopupMenuButton(
                            position: PopupMenuPosition.under,
                            offset: const Offset(0, 6),
                            tooltip: 'More',
                            itemBuilder: (context) {
                              return [
                                if (employeeProvider.hasExportPermission)...[
                                  PopupMenuItem(
                                    onTap: () {
                                      showModalBottomSheet(
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        context: context,
                                        requestFocus: false,
                                        builder: (context) {
                                          return const EmployeeExportDataModal();
                                        },
                                      );
                                    },
                                    child: const ListTile(
                                      leading: Icon(Icons.file_upload_outlined),
                                      title: Text('Export'),
                                    ),
                                  ),
                                ],

                                if (employeeProvider.hasCreatePermission)...[
                                  PopupMenuItem(
                                    onTap: () {},
                                    child: ExpansionTile(
                                      leading: const Icon(Icons.grid_view_rounded),
                                      title: const Text('Bulk Operations'),
                                      children: [
                                        ListTile(
                                          onTap: () {
                                            showModalBottomSheet(
                                              isScrollControlled: true,
                                              useSafeArea: true,
                                              context: context,
                                              requestFocus: false,
                                              builder: (context) {
                                                return const BulkAddEmployeesModal();
                                              },
                                            );
                                          },
                                          contentPadding: const EdgeInsets.only(left: 12),
                                          leading: const Icon(Icons.person_add_alt_rounded),
                                          title: const Text("Bulk Add Employees"),
                                        ),
                                        ListTile(
                                          onTap: () {
                                            showModalBottomSheet(
                                              isScrollControlled: true,
                                              useSafeArea: true,
                                              context: context,
                                              requestFocus: false,
                                              builder: (context) {
                                                return const BulkAddPersonalInformationModal();
                                              },
                                            );
                                          },
                                          contentPadding: const EdgeInsets.only(left: 12),
                                          leading: const Icon(Icons.contact_emergency_rounded),
                                          title: const Text("Bulk Add Personal Info"),
                                        ),
                                        ListTile(
                                          onTap: () {
                                            showModalBottomSheet(
                                              isScrollControlled: true,
                                              useSafeArea: true,
                                              context: context,
                                              requestFocus: false,
                                              builder: (context) {
                                                return const BulkAddContactInformationModal();
                                              },
                                            );
                                          },
                                          contentPadding: const EdgeInsets.only(left: 12),
                                          leading: const Icon(Icons.phone),
                                          title: const Text("Bulk Add Contact Info"),
                                        ),
                                        ListTile(
                                          onTap: () {
                                            showModalBottomSheet(
                                              isScrollControlled: true,
                                              useSafeArea: true,
                                              context: context,
                                              requestFocus: false,
                                              builder: (context) {
                                                return const BulkAddBankInformationModal();
                                              },
                                            );
                                          },
                                          contentPadding: const EdgeInsets.only(left: 12),
                                          leading: const Icon(Icons.attach_money_rounded),
                                          title: const Text("Bulk Add Bank Info"),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                              ];
                            },
                          ),
                        ],
                      ],
                      appBarBottomWidget: employeeProvider.hasViewPermission ?
                      PreferredSize(
                        preferredSize: const Size.fromHeight(kToolbarHeight),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                          child: CustomTextFormField(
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
                                Scaffold.of(context).openEndDrawer();
                              },
                              color: _selectedCompanyId != null ||
                                  _selectedLocationId != null ||
                                  _selectedDepartmentId != null ||
                                  _selectedDesignationId != null ||
                                  _selectedStatus != null ? Colors.red : null,
                              icon: const Icon(Icons.filter_alt_rounded),
                              tooltip: 'Search Filters',
                            ),
                          ),
                        ),
                      ) : null,
                    );
                  }
                ),

                Consumer<EmployeeProvider>(
                  builder: (context, provider, _) {
                    if (!provider.hasViewPermission) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 100,
                                  color: Colors.grey.withAlpha(120),
                                ),
                                const SizedBox(height: 12),

                                const Text(
                                  'You do not have permission to view this page',
                                ),
                              ],
                          ),
                        ),
                      );
                    }
                    if (provider.status == DataUiStatus.loading || provider.status == DataUiStatus.initial) {
                      return const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: EmployeeListSkeletonLoader())
                      );
                    }

                    if (provider.status == DataUiStatus.error) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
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
                      return SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 100,
                                  color: Colors.grey.withAlpha(120),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No employees found',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          )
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

              ],
            ),
          );
        }
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<BusinessCompanyProvider>(
          builder: (context, businessProvider, _) {
            final allCompanies = businessProvider.companies;
            final allLocations = businessProvider.locations;
            final allDepartments = businessProvider.departments;
            final allDesignations = businessProvider.designations;

            final companyValues = allCompanies
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            final filteredLocations = _selectedCompanyId == null
                ? allLocations
                : allLocations.where((l) => l.companyId == _selectedCompanyId).toList();

            final locationValues = filteredLocations
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            final filteredDepartments = allDepartments.where((d) {
              if (_selectedCompanyId != null && d.companyId != _selectedCompanyId) return false;
              if (_selectedLocationId != null && d.locationId != _selectedLocationId) return false;
              return true;
            }).toList();

            final departmentValues = filteredDepartments
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            final filteredDesignations = allDesignations.where((d) {
              if (_selectedCompanyId != null && d.companyId != _selectedCompanyId) return false;
              if (_selectedDepartmentId != null && d.departmentId != _selectedDepartmentId) return false;
              return true;
            }).toList();

            final designationValues = filteredDesignations
                .map((e) => e.title)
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
                  if (businessProvider.status == DataUiStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 4),
                  ],
                  if (businessProvider.status == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message: businessProvider.errorMessage ?? 'Failed to load filter data',
                      isExpanded: true,
                    ),
                  ],
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.start,
                    crossAxisAlignment: WrapCrossAlignment.start,
                    children: [
                      if (!(businessProvider.status == DataUiStatus.loading))...[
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
                                _selectedLocationId = null;
                                _selectedDepartmentId = null;
                                _selectedDesignationId = null;
                                return;
                              }
                              final matches = allCompanies.where((c) => c.name == value).toList();
                              _selectedCompanyId = matches.isEmpty ? null : matches.first.id;
                              _selectedLocationId = null;
                              _selectedDepartmentId = null;
                              _selectedDesignationId = null;
                            });
                          },
                        ),
                        SearchFilterDropdown(
                          label: 'Location',
                          icon: Icons.location_on_rounded,
                          width: filterWidth,
                          defaultValue: 'All Locations',
                          enabled: _selectedCompanyId != null,
                          selectedValue: _selectedLocationId == null
                              ? null
                              : FilterUtilityMethods.locationNameById(allLocations, _selectedLocationId),
                          values: locationValues,
                          onChanged: (value) {
                            setState(() {
                              if (_selectedCompanyId == null) {
                                _selectedLocationId = null;
                                _selectedDepartmentId = null;
                                _selectedDesignationId = null;
                                return;
                              }
                              if (value == null || value == 'All Locations') {
                                _selectedLocationId = null;
                                _selectedDepartmentId = null;
                                _selectedDesignationId = null;
                                return;
                              }
                              final matches = filteredLocations.where((l) => l.name == value).toList();
                              _selectedLocationId = matches.isEmpty ? null : matches.first.id;
                              _selectedDepartmentId = null;
                              _selectedDesignationId = null;
                            });
                          },
                        ),
                        SearchFilterDropdown(
                          label: 'Department',
                          icon: Icons.account_tree_rounded,
                          width: filterWidth,
                          defaultValue: 'All Departments',
                          enabled: _selectedCompanyId != null,
                          selectedValue: _selectedDepartmentId == null
                              ? null
                              : FilterUtilityMethods.departmentNameById(allDepartments, _selectedDepartmentId),
                          values: departmentValues,
                          onChanged: (value) {
                            setState(() {
                              if (_selectedCompanyId == null) {
                                _selectedDepartmentId = null;
                                _selectedDesignationId = null;
                                return;
                              }
                              if (value == null || value == 'All Departments') {
                                _selectedDepartmentId = null;
                                _selectedDesignationId = null;
                                return;
                              }
                              final matches = filteredDepartments.where((d) => d.name == value).toList();
                              _selectedDepartmentId = matches.isEmpty ? null : matches.first.id;
                              _selectedDesignationId = null;
                            });
                          },
                        ),
                        SearchFilterDropdown(
                          label: 'Designation',
                          icon: Icons.badge_rounded,
                          width: filterWidth,
                          defaultValue: 'All Designations',
                          enabled: _selectedCompanyId != null,
                          selectedValue: _selectedDesignationId == null
                              ? null
                              : FilterUtilityMethods.designationTitleById(allDesignations, _selectedDesignationId),
                          values: designationValues,
                          onChanged: (value) {
                            setState(() {
                              if (_selectedCompanyId == null) {
                                _selectedDesignationId = null;
                                return;
                              }
                              if (value == null || value == 'All Designations') {
                                _selectedDesignationId = null;
                                return;
                              }
                              final matches = filteredDesignations.where((d) => d.title == value).toList();
                              _selectedDesignationId = matches.isEmpty ? null : matches.first.id;
                            });
                          },
                        ),
                      ],

                      SearchFilterDropdown(
                        label: 'Status',
                        icon: Icons.tune_rounded,
                        width: filterWidth,
                        defaultValue: 'Status',
                        selectedValue: _selectedStatus,
                        values: context.select<EmployeeProvider, List<String>>((p) => p.employeeStatuses),
                        onChanged: (value) {
                          setState(() {
                            if (value == null || value == 'Status') {
                              _selectedStatus = null;
                              return;
                            }
                            _selectedStatus = value;
                          });
                        },
                      ),

                      // Align(
                      //   alignment: Alignment.centerRight,
                      //   child: IconButton(
                      //     visualDensity: VisualDensity.compact,
                      //     onPressed: () {
                      //       filtersMenuController.collapse();
                      //     },
                      //     icon: const Icon(Icons.keyboard_arrow_up_rounded),
                      //     tooltip: 'Close Search Filters',
                      //   ),
                      // ),
                    ],
                  ),
                  const Divider(height: 40,),

                  if(_selectedCompanyId != null || _selectedLocationId != null ||
                      _selectedDepartmentId != null || _selectedDesignationId != null ||
                      _selectedStatus != null)...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _selectedCompanyId =
                                _selectedLocationId =
                                _selectedDepartmentId =
                                _selectedDesignationId =
                                _selectedStatus = null;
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

