import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import '../../modals/accounting/audit_history_by_id_modal.dart';
import '../../modals/accounting/audit_history_modal.dart';
import '../../models/accounting_voucher_management_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

class VoucherManagement extends StatefulWidget {
  const VoucherManagement({super.key});

  static final statusColors = <String, Color>{
    'posted': Colors.green,
    'submitted': Colors.cyan,
    'reversed': AppTheme.dangerColor,
    'archived': Colors.grey
  };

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
    await context.read<AccountingVoucherManagementProvider>().fetchVouchers(

    );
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

  void _onSearch(String? value) {
    context.read<AccountingVoucherManagementProvider>().fetchVouchers(searchText: value);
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
    return AppShell(
      currentRoute: AppRoutes.accountingVoucherManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.vouchers.isNotEmpty ? _PageDataNavigationWidget(jumpController: _searchController) : null,
      floatingActionButton: provider.vouchersStatus == AccountingVoucherTypeStatus.loaded
      ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
      ? ExpandableFab(
        distance: 112,
        children: [
          if (provider.hasAuditViewModelPermission)...[
            ActionButton(
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  builder: (context) => const AuditHistoryModal(
                    feature: HistoryFeature.voucherManagement,
                  ),
                );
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
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight),
                  child: AnimatedSize(
                    alignment: AlignmentGeometry.bottomCenter,
                    duration: const Duration(milliseconds: 800),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                      child: textFormField(
                        context: context,
                        controller: _searchController,
                        hint: "Search Voucher No, Voucher type...",
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty ? IconButton(
                          onPressed: _searchController.clear,
                          icon: const Icon(Icons.close_rounded),
                        ) : null,
                        onFieldSubmitted: _onSearch
                      ),
                    ),
                  ),
                ),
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

              !provider.hasViewPermission ?
              SliverFillRemaining(
                hasScrollBody: false,
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.voucherManagement,
                    PermissionAction.view
                  )
                ),
              ) :
              provider.vouchersStatus == AccountingVoucherTypeStatus.loading || provider.utilsStatus == AccountingVoucherTypeStatus.loading
              ? const SliverFillRemaining(child: AccountingConfigSkeletonLoader(itemCount: 7, itemHeight: 80))
              : provider.vouchersStatus == AccountingVoucherTypeStatus.error
              ? SliverFillRemaining(child: Center(child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(provider.vouchersError ?? 'Failed to load currencies'),
              )))
              : provider.selectedCompanyUuid == null
              ? _noCompanySelectedView()
              : provider.vouchersStatus == AccountingVoucherTypeStatus.empty || provider.vouchers.isEmpty
              ? _noVouchersView()
              : provider.vouchersStatus == AccountingVoucherTypeStatus.initial ? const SizedBox.shrink()
              : _buildVouchersView(provider.vouchers),
            ]),
          );
        },
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No Company Selected.\nSelect Company to load Entries.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        )
    );
  }

  Widget _noVouchersView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.book_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Entries Found for the selected filters',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {

                },
                icon: const Icon(Icons.add),
                label: const Text('Create Voucher'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVouchersView(List<VoucherModel> vouchers) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemBuilder: (context, index) {
          final voucher = vouchers[index];
          return VoucherCard(voucher: voucher);
        },
        itemCount: vouchers.length,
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
                          provider.clearFilters();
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
                      selectedValue: provider.selectedVoucherType != null
                      ? "${provider.selectedVoucherType?.name} (${provider.selectedVoucherType?.category})"
                      : null,
                      values: voucherTypeValues,
                      onChanged: (value) {
                        if (value == null || value == 'All Companies') {
                          provider.selectVoucherType(null);
                          return;
                        }

                        final name = value.split('(').firstOrNull;
                        final category = value
                            .split('(')
                            .lastOrNull
                            ?.replaceAll(')', '');
                        final matches = provider.companyVoucherTypes
                            .where((c) {
                              return c.name == name?.trim() && c.category == category?.trim();
                            })
                            .toList(growable: false);
                        provider.selectVoucherType(
                          matches.isEmpty ? null : matches.first.id,
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    textFormField(
                      context: context,
                      controller: _filterDateFromController,
                      label: 'Date From',
                      labelTrailing: provider.selectedDateFrom != null ? TextButton(
                        onPressed: () {
                          _filterDateFromController.clear();
                          provider.selectFilterDateFrom(null);
                        },
                        child: const Text('Clear'),
                      ) : null,
                      hint: 'dd-mm-yyyy',
                      isReadOnly: true,
                      suffixIcon: const Icon(Icons.calendar_month_rounded, size: 20,),
                      onTap: () async {
                        _pickStartDate();
                      }
                    ),

                    const SizedBox(height: 16),

                    textFormField(
                      context: context,
                      controller: _filterDateToController,
                      label: 'Date To',
                      labelTrailing: provider.selectedDateTo != null ? TextButton(
                        onPressed: () {
                          _filterDateToController.clear();
                          provider.selectFilterDateTo(null);
                        },
                        child: const Text('Clear'),
                      ) : null,
                      hint: 'dd-mm-yyyy',
                      isReadOnly: true,
                      suffixIcon: const Icon(Icons.calendar_month_rounded, size: 20,),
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

class _PageDataNavigationWidget extends StatelessWidget {
  final TextEditingController jumpController;

  const _PageDataNavigationWidget({super.key, required this.jumpController});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingVoucherManagementProvider>();
    final isLoading = provider.vouchersStatus == AccountingVoucherTypeStatus.loading;

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor.withAlpha(90),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [

                IconButton(
                  tooltip: 'Go to first page',
                  onPressed: provider.currentPage == 1
                      ? null
                      : () {
                    if (isLoading) return;
                    provider.goToFirstPage();
                  },
                  icon: const Icon(Icons.keyboard_double_arrow_left_rounded),
                ),

                const SizedBox(width: 4),

                IconButton.filled(
                  tooltip: 'Go to previous page',
                  onPressed: !provider.canGoPrevious
                      ? null
                      : () {
                    if (isLoading) return;
                    provider.goToPreviousPage();
                  },
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: provider.canGoPrevious
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Theme.of(context).colorScheme.onSurface.withAlpha(127),
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: textFormField(
                    onFieldSubmitted: isLoading
                        ? null
                        : (value) {
                      if (value == null || value.isEmpty) return;
                      final page = int.tryParse(value.trim());
                      if (page == null) return;
                      provider.jumpToPage(page);
                    },
                    context: context,
                    controller: jumpController,
                    textInputType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    hint: 'Jump to',
                    isDense: true,
                  ),
                ),

                const SizedBox(width: 8),

                IconButton.filled(
                  tooltip: 'Go to next page',
                  onPressed: !provider.canGoNext
                      ? null
                      : () {
                    if (isLoading) return;
                    provider.goToNextPage();
                  },
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                ),

                const SizedBox(width: 4),

                IconButton(
                  tooltip: 'Go to last page',
                  onPressed: provider.currentPage == provider.totalPages
                      ? null
                      : () {
                    if (isLoading) return;
                    provider.goToLastPage();
                  },
                  icon: const Icon(
                    Icons.keyboard_double_arrow_right_rounded,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class VoucherCard extends StatelessWidget {
  final VoucherModel voucher;
  const VoucherCard({super.key, required this.voucher});

  _openEditModal(BuildContext context) {

  }

  _openSubmitModal(BuildContext context) async {

  }

  _exportVoucher() {

  }

  _openHistoryModal() {

  }

  @override
  Widget build(BuildContext context) {
    log(voucher.status, name: 'Voucher Status');
    final actions = <PopupMenuEntry>[
      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasEditPermission
      ) && voucher.status == 'DRAFT')...[
        PopupMenuItem(
          onTap: _openEditModal(context),
          child: const Text("Edit Entry"),
        ),

        PopupMenuItem(
          onTap: () async {
            await showDialog(
              context: context,
              builder: (context) {
                return ConfirmSubmitDialog(
                  title: 'Confirm Submit',
                  subtitle: "Post voucher \"${voucher.voucherNumber}\"?",
                  content: Text(
                      voucher.voucherNumber,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold
                      )
                  ),
                  isIrreversible: true,
                  onConfirm: () async {
                    // await context.read<AccountingVoucherManagementProvider>().postVoucher(voucher.uuid);
                  },
                );
              }
            );
          },
          child: const Text("Submit Entry"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasDeletePermission
      ) && (voucher.status == 'DRAFT' || voucher.status == 'SUBMITTED'
          || voucher.status == 'RESUBMITTED'))...[
        PopupMenuItem(
          onTap: () async {
            await showDialog(
              context: context,
              builder: (context) {
                return DeleteDialog(
                  title: 'Delete Voucher Management',
                  subtitle: "Are you sure you want to delete this voucher entry?",
                  content: Text(
                    voucher.voucherNumber,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold
                    )
                  ),
                  isIrreversible: true,
                  onDelete: () async {
                    await context.read<AccountingVoucherManagementProvider>().archiveVoucherEntry(voucher.uuid);
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                );
              }
            );
          },
          child: const Text("Delete Entry"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasExportPermission
      ))...[
        PopupMenuItem(
          onTap: _exportVoucher,
          child: const Text("Export Voucher"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasAuditViewPermission
      ))...[
        PopupMenuItem(
          onTap: () {
            showModalBottomSheet(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (context) => AuditHistoryByIdModal(
                feature: HistoryFeature.voucherManagement,
                // historyType: null,
                id: voucher.uuid,
              ),
            );
          },
          child: const Text("Audit History"),
        ),
      ],
    ];
    return InkWell(
      onTap: () {

      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        GenericChip(
                          label: "# ${voucher.voucherNumber}",
                          labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold
                          ),
                          color: Colors.blueGrey,
                        ),
                        SolidColorChip(
                          label: voucher.status,
                          labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold
                          ),
                          color: VoucherManagement.statusColors[voucher.status.toLowerCase()] ?? AppTheme.primaryColor
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton(
                    padding: EdgeInsets.zero,
                    itemBuilder: (context) => actions
                  ),
                ],
              ),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: IconLeadingRow(
                      icon: Icons.calendar_month_rounded,
                      child: TitleValueText(
                        title: 'Date',
                        value: DateFormat('dd-MM-yyyy').format(voucher.date),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: IconLeadingRow(
                      icon: Icons.access_time_rounded,
                      child: TitleValueText(
                        title: 'Period',
                        value: voucher.periodName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              IconLeadingRow(
                icon: Icons.insert_drive_file_rounded,
                child: TitleValueText(
                  title: 'Type',
                  value: voucher.voucherTypeName,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),


              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127)
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Debit',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(
                            voucher.totalDebit.toStringAsFixed(2),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold
                            ),
                          )
                        ],
                      ),
                    ),
                    const SizedBox(width: 12,),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Credit',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(
                            voucher.totalCredit.toStringAsFixed(2),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold
                            ),
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
      )
    );
  }



}

