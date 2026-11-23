import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/overtime_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/overtime_provider.dart';
import '../../providers/attendanceProviders/overtime_type_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/input_formatting.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'overtime_record_tab.dart';
import '../../routes/app_navigation.dart';

String formatDateTime(DateTime? dt) {
  if (dt == null) return 'N/A';
  return DateFormat('MMM dd, yyyy • hh:mm a').format(dt.toLocal());
}

// ── Outer Overtime Screen (2 tabs, each a standalone list) ──────────────────

class OvertimeScreen extends StatefulWidget {
  const OvertimeScreen({super.key});

  @override
  State<OvertimeScreen> createState() => _OvertimeScreenState();
}

class _OvertimeScreenState extends State<OvertimeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<OvertimeProvider>();
      provider.resetState();
      await provider.checkPermission(context: context, forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OvertimeProvider>();

    return AppShell(
      currentRoute: AppRoutes.attendanceOvertime,
      child: Builder(
        builder: (context) {
          if (provider.permissionStatus == DataUiStatus.initial ||
              provider.permissionStatus == DataUiStatus.loading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!provider.hasViewPermission) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.overtime,
                    PermissionAction.view,
                  ),
                ),
              ),
            );
          }

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Overtime Management',
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: const [
                      TabHeader(
                        title: 'Overtime Type',
                        icon: Icons.timelapse_rounded,
                      ),
                      TabHeader(
                        title: 'Overtime Record',
                        icon: Icons.fact_check_outlined,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: const [OvertimeTypeTab(), OvertimeRecordTab()],
            ),
          );
        },
      ),
    );
  }
}

// ── Overtime Type Tab ────────────────────────────────────────────────────────

class OvertimeTypeTab extends StatefulWidget {
  const OvertimeTypeTab({super.key});

  @override
  State<OvertimeTypeTab> createState() => _OvertimeTypeTabState();
}

class _OvertimeTypeTabState extends State<OvertimeTypeTab> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<OvertimeTypeProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        slot: 'types',
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<OvertimeTypeProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<OvertimeTypeProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<OvertimeTypeProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.overtimeTypeModelHistory,
        fallbackModelName: 'Overtime Type',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, int id) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<OvertimeTypeProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Overtime Type History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.name ?? 'Overtime Type',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Future<void> _openCreateModal(
    BuildContext context,
    OvertimeTypeProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => OvertimeTypeFormModal(
        mode: OvertimeTypeModalMode.create,
        defaultCompanyId: companyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await context.read<OvertimeTypeProvider>().createOvertimeType(result);
  }

  Future<void> _openModal(
    BuildContext context,
    OvertimeTypeListItemModel item, {
    required OvertimeTypeModalMode mode,
  }) async {
    final provider = context.read<OvertimeTypeProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => OvertimeTypeFormModal(
        mode: mode,
        item: item,
        hasUpdatePermission: provider.hasUpdatePermission,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateOvertimeType(item.id, result);
  }

  void _confirmDelete(BuildContext context, OvertimeTypeListItemModel item) {
    final provider = context.read<OvertimeTypeProvider>();
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Overtime Type',
        subtitle: 'Are you sure you want to delete this overtime type?',
        content: Text(
          item.overtimeName,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          await provider.deleteOvertimeType(item.id);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OvertimeTypeProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: provider.overtimeTypes.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: _buildFab(context, provider),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search by Overtime name, Overtime code...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        tooltip: 'Overtime Type Filters',
                        onPressed: () => _openFiltersSheet(context),
                        icon: const Icon(Icons.filter_alt_rounded),
                      ),
                    ],
                  ),
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),

            if (provider.actionPermissionStatus == DataUiStatus.initial ||
                provider.actionPermissionStatus == DataUiStatus.loading ||
                provider.utilsStatus == DataUiStatus.loading ||
                provider.listStatus == DataUiStatus.loading) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
              ),
            ] else if (!provider.hasViewPermission) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.overtimeType,
                    PermissionAction.view,
                  ),
                ),
              ),
            ] else if (provider.utilsStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.utilsError ?? 'Failed to load filter data',
                    ),
                  ),
                ),
              ),
            ] else if (provider.selectedCompany == null) ...[
              _noCompanySelectedView(),
            ] else if (provider.listStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.listError ?? 'Failed to load overtime types',
                    ),
                  ),
                ),
              ),
            ] else if (provider.listStatus == DataUiStatus.empty) ...[
              _noItemsView(provider),
            ] else if (provider.listStatus == DataUiStatus.initial) ...[
              const SliverToBoxAdapter(child: SizedBox.shrink()),
            ] else ...[
              _buildListView(provider.overtimeTypes, provider),
            ],
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(BuildContext context, OvertimeTypeProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    if (provider.overtimeTypes.isNotEmpty &&
        provider.listStatus == DataUiStatus.loaded) {
      if (!canCreate && !canShowModelHistory) return null;
      return ExpandableFab(
        distance: 112,
        children: [
          if (canShowModelHistory)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Overtime Type History',
            ),
          if (canCreate)
            ActionButton(
              onPressed: () => _openCreateModal(context, provider),
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Overtime Type',
            ),
        ],
      );
    }

    if (canCreate) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: () => _openCreateModal(context, provider),
        tooltip: 'Create Overtime Type',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildListView(
    List<OvertimeTypeListItemModel> items,
    OvertimeTypeProvider provider,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => OvertimeTypeCard(
          item: items[index],
          calculationTypeLabel:
              provider.calculationTypes[items[index].calculationType] ??
              items[index].calculationType,
          hasUpdatePermission: provider.hasUpdatePermission,
          hasDeletePermission: provider.hasDeletePermission,
          hasAuditViewPermission: provider.hasAuditViewPermission,
          onView: () => _openModal(
            context,
            items[index],
            mode: OvertimeTypeModalMode.view,
          ),
          onEdit: () => _openModal(
            context,
            items[index],
            mode: OvertimeTypeModalMode.edit,
          ),
          onDelete: () => _confirmDelete(context, items[index]),
          onViewHistory: () => _openHistoryByIdModal(context, items[index].id),
        ),
      ),
    );
  }

  void _openFiltersSheet(BuildContext context) {
    showFeatureFilterBottomSheet(
      context,
      builder: (context) => Consumer<OvertimeTypeProvider>(
        builder: (context, provider, _) {
          return FeatureFilterBottomSheet(
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 1,
            onReset: () {
              provider.resetFilters();
              setState(() {
                _filterCompanySearchController.clear();
                _searchController.clear();
              });
            },
            children: [
              CompanyFilterDropdown<OvertimeCompanyModel>(
                isDense: true,
                items: provider.companies,
                displayText: (c) => c.name,
                idOf: (c) => c.id,
                selectedId: provider.selectedCompanyId,
                searchController: _filterCompanySearchController,
                onChanged: (id) {
                  provider.selectCompany(id as int?);
                  _filterCompanySearchController.clear();
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _noItemsView(OvertimeTypeProvider provider) {
    final isFiltered = _searchController.text.isNotEmpty;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.timelapse_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Overtime Types Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search.'
                    : 'No overtime types found for this company.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Overtime Type'),
                ),
              ],
            ],
          ),
        ),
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
            'No Company Selected.\nSelect a company from filters to load Overtime Types.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ── Overtime Type Card ───────────────────────────────────────────────────────

class OvertimeTypeCard extends StatelessWidget {
  final OvertimeTypeListItemModel item;
  final String calculationTypeLabel;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const OvertimeTypeCard({
    super.key,
    required this.item,
    required this.calculationTypeLabel,
    required this.hasUpdatePermission,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onView,
    this.onEdit,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final canEdit = hasUpdatePermission && onEdit != null;
    final canDelete = hasDeletePermission && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;

    return InkWell(
      onTap: onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 8, 6, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                SolidColorChip(
                                  label: item.overtimeCode,
                                  color: AppTheme.secondaryColor,
                                  labelStyle: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                SolidColorChip(
                                  label: item.isActive ? 'Active' : 'Inactive',
                                  color: item.isActive
                                      ? Colors.green
                                      : Colors.grey,
                                  labelStyle: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                              ],
                            ),
                          ),

                          Text(
                            item.overtimeName,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),

                  PopupMenuButton(
                    itemBuilder: (context) => [
                      if (onView != null) ...[
                        PopupMenuItem(onTap: onView, child: const Text('View')),
                      ],

                      if (canEdit) ...[
                        PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                      ],

                      if (canDelete) ...[
                        PopupMenuItem(
                          onTap: () => onDelete?.call(),
                          child: const Text('Delete'),
                        ),
                      ],

                      if (canViewHistory) ...[
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('Audit History'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.all(6),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  color: Colors.blueGrey.withAlpha(60),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Calculation Type:',
                          value: calculationTypeLabel,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Rate Multiplier:',
                          value: item.rateMultiplier,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),

                    Text(
                      item.companyName,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Overtime Type Form Modal (Create / Edit / View — same modal) ────────────

enum OvertimeTypeModalMode { create, edit, view }

class OvertimeTypeFormModal extends StatefulWidget {
  final OvertimeTypeModalMode mode;
  final OvertimeTypeListItemModel? item;
  final int? defaultCompanyId;
  final bool hasUpdatePermission;

  const OvertimeTypeFormModal({
    super.key,
    required this.mode,
    this.item,
    this.defaultCompanyId,
    this.hasUpdatePermission = false,
  });

  @override
  State<OvertimeTypeFormModal> createState() => _OvertimeTypeFormModalState();
}

class _OvertimeTypeFormModalState extends State<OvertimeTypeFormModal> {
  final _nameController = TextEditingController();
  final _rateMultiplierController = TextEditingController(text: '1.0');
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();

  late bool _isEditing;
  int? _selectedCompanyId;
  String? _selectedCalculationType;
  bool _isActive = true;

  bool get _isReadOnly =>
      widget.mode == OvertimeTypeModalMode.view && !_isEditing;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.mode != OvertimeTypeModalMode.view;

    final item = widget.item;
    if (item != null) {
      _nameController.text = item.overtimeName;
      _rateMultiplierController.text = item.rateMultiplier;
      _descriptionController.text = item.description;
      _selectedCompanyId = item.companyId;
      _selectedCalculationType = item.calculationType.isEmpty
          ? null
          : item.calculationType;
      _isActive = item.isActive;
    } else {
      _selectedCompanyId = widget.defaultCompanyId;
      _selectedCalculationType = 'HOURLY';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _rateMultiplierController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'company': _selectedCompanyId,
      'overtime_name': _nameController.text.trim(),
      'calculation_type': _selectedCalculationType,
      'rate_multiplier':
          double.tryParse(_rateMultiplierController.text.trim()) ?? 0,
      'is_active': _isActive,
      'description': _descriptionController.text.trim(),
    };
  }

  void _submit() {
    if (_nameController.text.trim().isEmpty) {
      CustomToast.showToast(
        'Please enter an overtime type name',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedCompanyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }
    if (_selectedCalculationType == null) {
      CustomToast.showToast(
        'Please select a calculation type',
        type: ToastType.warning,
      );
      return;
    }
    final rate = double.tryParse(_rateMultiplierController.text.trim());
    if (rate == null || rate <= 0 || rate > 10) {
      CustomToast.showToast(
        'Rate multiplier must be greater than 0 and at most 10',
        type: ToastType.warning,
      );
      return;
    }

    Navigator.pop(context, _buildPayload());
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<OvertimeTypeProvider>(
      builder: (context, provider, _) {
        final calculationOptions = provider.calculationTypeOptions;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: MediaQuery.of(context).viewInsets.bottom + 8,
            ),
            child: CustomScrollView(
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: widget.mode == OvertimeTypeModalMode.create
                      ? Icons.add_circle_outline_rounded
                      : _isReadOnly
                      ? Icons.timelapse_rounded
                      : Icons.edit_note_rounded,
                  title: widget.mode == OvertimeTypeModalMode.create
                      ? 'Create Overtime Type'
                      : _isReadOnly
                      ? 'Overtime Type Details'
                      : 'Edit Overtime Type',
                  onClose: () => Navigator.pop(context),
                ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      CustomTextFormField(
                        isRequired: true,
                        controller: _nameController,
                        label: 'Overtime Name',
                        hint: 'e.g. Regular Overtime',
                        isReadOnly: _isReadOnly,
                      ),
                      const SizedBox(height: 16),

                      CompanyFilterDropdown<OvertimeCompanyModel>(
                        isRequired: true,
                        enabled: !_isReadOnly,
                        items: provider.companies,
                        displayText: (c) => c.name,
                        idOf: (c) => c.id,
                        selectedId: _selectedCompanyId,
                        searchController: _companySearchController,
                        onChanged: (id) =>
                            setState(() => _selectedCompanyId = id as int?),
                      ),
                      const SizedBox(height: 16),

                      EntityFilterDropdown<KeyLabelOption>(
                        isRequired: true,
                        label: 'Calculation Type',
                        icon: Icons.calculate_outlined,
                        defaultValue: 'Select Calculation Type',
                        enabled: !_isReadOnly,
                        items: calculationOptions,
                        displayText: (o) => o.label,
                        idOf: (o) => o.key,
                        selectedId: _selectedCalculationType,
                        onChanged: (id) => setState(
                          () => _selectedCalculationType = id as String?,
                        ),
                      ),
                      const SizedBox(height: 16),

                      CustomTextFormField(
                        isRequired: true,
                        controller: _rateMultiplierController,
                        label: 'Rate Multiplier',
                        hint: 'e.g. 1.5 (0 < value <= 10)',
                        isReadOnly: _isReadOnly,
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                      ),
                      const SizedBox(height: 16),

                      CustomTextFormField(
                        controller: _descriptionController,
                        label: 'Description',
                        hint: 'Optional description',
                        isReadOnly: _isReadOnly,
                        minLines: 2,
                        maxLines: 5,
                      ),
                      const SizedBox(height: 8),

                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _isActive,
                        onChanged: _isReadOnly
                            ? null
                            : (value) => setState(() => _isActive = value),
                        title: const Text('Active'),
                      ),
                      const SizedBox(height: 16),

                      if (_isReadOnly) ...[
                        if (widget.hasUpdatePermission)
                          ElevatedButton.icon(
                            onPressed: () => setState(() => _isEditing = true),
                            icon: const Icon(Icons.edit_rounded),
                            label: const Text('Edit Overtime Type'),
                          ),
                      ] else ...[
                        ElevatedButton.icon(
                          onPressed: _submit,
                          icon: Icon(
                            widget.mode == OvertimeTypeModalMode.create
                                ? Icons.save_rounded
                                : Icons.check_circle_outline_rounded,
                          ),
                          label: Text(
                            widget.mode == OvertimeTypeModalMode.create
                                ? 'Create Overtime Type'
                                : 'Update Overtime Type',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
