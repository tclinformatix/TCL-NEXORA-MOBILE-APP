import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:provider/provider.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

class VoucherManagement extends StatefulWidget {
  const VoucherManagement({super.key});

  @override
  State<VoucherManagement> createState() => _VoucherManagementState();
}

class _VoucherManagementState extends State<VoucherManagement> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterDateFromController = TextEditingController();
  final TextEditingController _filterDateToController = TextEditingController();

  _refresh() async {
    final provider = context.read<AccountingVoucherManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyUuid == null) return;
    // await context.read<AccountingJournalTypeProvider>().fetchJournals(
    //   companyUuid: provider.selectedCompanyUuid!,
    // );
  }

  Future<void> _pickStartDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 5),
    );

    if (date == null) return;
    if (!mounted) return;
    _filterDateFromController.text = DateFormat('dd-MM-yyyy').format(date);
    context.read<AccountingVoucherManagementProvider>().selectFilterDateFrom(date);
  }

  Future<void> _pickEndDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 5),
    );

    if (date == null) return;
    if (!mounted) return;
    _filterDateToController.text = DateFormat('dd-MM-yyyy').format(date);
    context.read<AccountingVoucherManagementProvider>().selectFilterDateTo(date);
  }

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _refresh();
    });
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterDateFromController.dispose();
    _filterDateToController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingVoucherManagementProvider>();
    log("Create: ${provider.hasCreatePermission}, AuditModel: ${provider.hasAuditViewModelPermission}", name: "VoucherManagement.build");
    return AppShell(
      currentRoute: AppRoutes.accountingVoucherManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.vouchersStatus == AccountingVoucherTypeStatus.loaded
      ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
      ? ExpandableFab(
        distance: 112,
        children: [
          if (provider.hasAuditViewModelPermission)...[
            ActionButton(
              onPressed: () {

              },
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Voucher Model History',
            ),
          ],

          if (provider.hasCreatePermission)...[
            ActionButton(
              onPressed: () {

              },
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Voucher',
            ),
          ],
        ],
      ) : null
      : provider.hasCreatePermission
      ? FloatingActionButton(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          onPressed: () {

          },
          tooltip: 'Create Voucher',
          child: const Icon(Icons.add_rounded),
      ) : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () {
              return _refresh();
            },
            child: CustomScrollView(slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Voucher Management',
                actions: [
                  IconButton(
                    tooltip: 'Voucher Filters',
                    onPressed: () {
                      Scaffold.of(context).openEndDrawer();
                    },
                    icon: const Icon(Icons.filter_alt_rounded,)
                  ),
                ],
              ),

            ]),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<AccountingVoucherManagementProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.companies
                    .map((e) => e.name)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();

            final voucherTypeValues =
                provider.companyVoucherTypes
                    .where((e) => e.name.isNotEmpty)
                    .map((e) => "${e.name} (${e.category})")
                    .toList(growable: false)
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
                              const Expanded(child: Text("Filters")),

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

                  if (provider.utilsStatus ==
                      AccountingVoucherTypeStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 1),
                  ] else if (provider.utilsStatus ==
                      AccountingVoucherTypeStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message:
                          provider.utilsError ??
                          'Failed to load company filter data',
                      isExpanded: true,
                    ),
                  ] else if (provider.utilsStatus ==
                      AccountingVoucherTypeStatus.loaded) ...[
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

                        final matches = provider.companies
                            .where((c) => c.name == value)
                            .toList();
                        provider.selectCompany(
                          matches.isEmpty ? null : matches.first.id,
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
                      label: 'Voucher Type',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'All Voucher Types',
                      enabled: provider.selectedCompanyUuid != null,
                      selectedValue: provider.selectedVoucher?.name,
                      values: voucherTypeValues,
                      onChanged: (value) {
                        if (value == null || value == 'All Companies') {
                          provider.selectVoucher(null);
                          return;
                        }

                        final name = value.split('(').firstOrNull;
                        final category = value
                            .split('(')
                            .lastOrNull
                            ?.replaceAll(')', '');
                        final matches = provider.companyVoucherTypes
                            .where((c) {
                              return c.name == name && c.category == category;
                            })
                            .toList(growable: false);
                        provider.selectVoucher(
                          matches.isEmpty ? null : matches.first.id,
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    textFormField(
                      context: context,
                      controller: _filterDateFromController,
                      label: 'Date From',
                      hint: 'dd-mm-yyyy',
                      isReadOnly: true,
                      suffixIcon: const Icon(Icons.calendar_today_rounded),
                      onTap: () async {
                        _pickStartDate();
                      }
                    ),

                    const SizedBox(height: 16),

                    textFormField(
                      context: context,
                      controller: _filterDateToController,
                      label: 'Date To',
                      hint: 'dd-mm-yyyy',
                      isReadOnly: true,
                      suffixIcon: const Icon(Icons.calendar_today_rounded),
                      onTap: () async {
                        _pickEndDate();
                      }
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
                      label: 'Status',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'All Status',
                      enabled: provider.selectedCompanyUuid != null,
                      selectedValue: provider.selectedVoucherStatus,
                      values: provider.companyVoucherStatuses,
                      onChanged: (value) {
                        if (value == null || value == 'All Status') {
                          provider.selectVoucherStatus(null);
                          return;
                        }
                        provider.selectVoucherStatus(value);
                      }
                    ),
                  ] else ...[
                    const SizedBox.shrink(),
                  ],

                  const Divider(height: 40),

                  if (provider.selectedCompanyUuid != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.clearFilters();
                          _searchController.clear();
                          _filterDateFromController.clear();
                          _filterDateToController.clear();
                        },
                        child: const Text('Clear All'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
