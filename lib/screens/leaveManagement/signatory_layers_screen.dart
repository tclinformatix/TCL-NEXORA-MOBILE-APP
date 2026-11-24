import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/signatory_layer_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/leaveManagementProviders/signatory_layers_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/signatory_layer_form_modals.dart';
import 'modals/signatory_layer_signatories_sheet.dart';
import 'utils/signatory_layer_step_breadcrumb.dart';
import 'utils/signatory_layer_utils.dart';

/// Signatory layers of a leave policy.
///
/// The layer endpoint needs a company, a location and a leave type, so the
/// screen is four sequential paginated lists — Company, Location, Leave Type,
/// then the layers themselves — with a breadcrumb showing (and letting the
/// user step back through) the path. Creating, bulk creating and the model
/// audit history live on the last step.
class SignatoryLayersScreen extends StatefulWidget {
  const SignatoryLayersScreen({super.key});

  @override
  State<SignatoryLayersScreen> createState() => _SignatoryLayersScreenState();
}

class _SignatoryLayersScreenState extends State<SignatoryLayersScreen> {
  final _searchController = TextEditingController();
  final _departmentSearchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _departmentSearchDebounce;
  String _departmentQuery = '';

  @override
  void initState() {
    super.initState();
    // The filter dropdown's own search box has no change hook, so the search
    // is driven from its controller.
    _departmentSearchController.addListener(_onDepartmentSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<SignatoryLayersProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchStep(force: true);
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _departmentSearchDebounce?.cancel();
    _searchController.dispose();
    _departmentSearchController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) context.read<SignatoryLayersProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<SignatoryLayersProvider>().clearSearch();
  }

  void _onDepartmentSearchChanged() {
    final query = _departmentSearchController.text.trim();
    if (query == _departmentQuery) return;
    _departmentQuery = query;
    _departmentSearchDebounce?.cancel();
    _departmentSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<SignatoryLayersProvider>().searchFilterDepartments(query);
      }
    });
  }

  /// Every step change starts from an empty search box.
  void _resetSearchText() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _departmentSearchDebounce?.cancel();
    _departmentQuery = '';
    _departmentSearchController.clear();
    setState(() {});
  }

  void _navigate(Future<void> Function() action) {
    _resetSearchText();
    action();
  }

  Future<void> _refresh() async {
    final provider = context.read<SignatoryLayersProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchStep(force: true),
      if (provider.step == SignatoryLayerStep.layers &&
          provider.filterStatus != DataUiStatus.loaded)
        provider.fetchFilterDepartments(),
    ]);
  }

  Future<void> _openCreate(SignatoryLayersProvider provider) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SignatoryLayerCreateModal(
        defaultCompany: provider.selectedCompany,
        defaultLocation: provider.selectedLocation,
        defaultLeaveType: provider.selectedLeaveType,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createLayer(result);
  }

  Future<void> _openBulkCreate(SignatoryLayersProvider provider) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SignatoryLayerBulkCreateModal(
        defaultCompany: provider.selectedCompany,
        defaultLocation: provider.selectedLocation,
        defaultLeaveType: provider.selectedLeaveType,
      ),
    );
    if (result == null || !mounted) return;
    await provider.bulkCreateLayers(result);
  }

  Future<void> _openEdit(
    SignatoryLayersProvider provider,
    SignatoryLayerListItemModel layer,
  ) async {
    final companyId = provider.selectedCompany?.id;
    if (companyId == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SignatoryLayerEditModal(
        seed: SignatoryLayerEditSeed.fromListItem(layer, companyId: companyId),
      ),
    );
    if (result == null || !mounted) return;
    await provider.updateLayer(layer.id, result);
  }

  void _openDetails(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.signatoryLayerDetails,
      arguments: id,
    );
  }

  void _openSignatories(SignatoryLayerListItemModel layer) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SignatoryLayerSignatoriesSheet(layer: layer),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.leaveSignatoryLayerModelHistory,
        fallbackModelName: 'Signatory Layer',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistory(SignatoryLayerListItemModel layer) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SignatoryLayersProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(layer.id, force: true),
          title: 'Signatory Layer History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.title ??
                'Layer ${layer.layer} (${layer.leavePolicy.leaveType})',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    SignatoryLayersProvider provider,
    SignatoryLayerListItemModel layer,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Signatory Layer',
        subtitle:
            'Delete Layer ${layer.layer} (${layer.leavePolicy.leaveType})?',
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          await provider.deleteLayer(layer.id);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryLayersProvider>();
    final showPagination =
        provider.hasViewPermission && provider.currentItemCount > 0;
    return AppShell(
      currentRoute: AppRoutes.signatoryLayers,
      endDrawer: _buildFilters(),
      bottomNavBar: showPagination
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              onPageSizeChanged: provider.changePageSize,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Signatory Layers',
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(
                    kToolbarHeight + 6 + SignatoryLayerStepBreadcrumb.height,
                  ),
                  child: Column(
                    children: [
                      SignatoryLayerStepBreadcrumb(
                        currentStep: provider.step,
                        labelFor: provider.labelFor,
                        onStepTap: (step) =>
                            _navigate(() => provider.goToStep(step)),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                        child: CustomTextFormField(
                          controller: _searchController,
                          hint: _searchHint(provider.step),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                ),
                          // Only the layer list has a filter (department).
                          suffixIcon: provider.step == SignatoryLayerStep.layers
                              ? IconButton(
                                  tooltip: 'Signatory Layer Filters',
                                  onPressed: () =>
                                      Scaffold.of(context).openEndDrawer(),
                                  icon: Badge(
                                    isLabelVisible: provider.activeFilterCount > 0,
                                    label: Text('${provider.activeFilterCount}'),
                                    child: const Icon(Icons.filter_alt_rounded),
                                  ),
                                )
                              : null,
                          onChanged: (value) =>
                              _onSearchChanged(value?.trim() ?? ''),
                        ),
                      ),

                    ],
                  ),
                ),
              ),
              ..._body(provider),
            ],
          ),
        ),
      ),
    );
  }

  String _searchHint(SignatoryLayerStep step) => switch (step) {
    SignatoryLayerStep.company => 'Search companies...',
    SignatoryLayerStep.location => 'Search locations...',
    SignatoryLayerStep.leaveType => 'Search leave types...',
    SignatoryLayerStep.layers => 'Search signatory layers...',
  };

  List<Widget> _body(SignatoryLayersProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [_skeleton];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.signatoryLayers,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    switch (provider.listStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const [_skeleton];
      case DataUiStatus.error:
        return [
          _message(
            provider.listError ?? 'Failed to load ${provider.step.label}',
          ),
        ];
      case DataUiStatus.empty:
        return [_empty(provider)];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 80),
            sliver: SliverList.builder(
              itemCount: provider.currentItemCount,
              itemBuilder: (context, index) => _buildItem(provider, index),
            ),
          ),
        ];
    }
  }

  static const _skeleton = SliverFillRemaining(
    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 96),
  );

  Widget _buildItem(SignatoryLayersProvider provider, int index) {
    switch (provider.step) {
      case SignatoryLayerStep.company:
        final company = provider.companies[index];
        return _StepItemCard(
          icon: Icons.apartment_rounded,
          title: company.name,
          trailing: company.shortName == null || company.shortName!.isEmpty
              ? null
              : GenericChip(label: company.shortName!, color: Colors.blueGrey),
          onTap: () => _navigate(() => provider.selectCompany(company)),
        );
      case SignatoryLayerStep.location:
        final location = provider.locations[index];
        return _StepItemCard(
          icon: Icons.location_on_outlined,
          title: location.name,
          onTap: () => _navigate(() => provider.selectLocation(location)),
        );
      case SignatoryLayerStep.leaveType:
        final leaveType = provider.leaveTypes[index];
        return _StepItemCard(
          icon: Icons.event_note_outlined,
          title: leaveType.leaveType,
          onTap: () => _navigate(() => provider.selectLeaveType(leaveType)),
        );
      case SignatoryLayerStep.layers:
        final layer = provider.layers[index];
        return SignatoryLayerListCard(
          layer: layer,
          onTap: () => _openDetails(layer.id),
          onViewSignatories: () => _openSignatories(layer),
          onEdit: provider.hasUpdatePermission
              ? () => _openEdit(provider, layer)
              : null,
          onHistory: provider.hasAuditViewPermission
              ? () => _openHistory(layer)
              : null,
          onDelete: provider.hasDeletePermission
              ? () => _confirmDelete(provider, layer)
              : null,
        );
    }
  }

  Widget? _buildFab(SignatoryLayersProvider provider) {
    if (provider.step != SignatoryLayerStep.layers ||
        !provider.hasViewPermission ||
        provider.permissionStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Signatory Layer Audit History',
        ),
      if (provider.hasCreatePermission)
        ActionButton(
          onPressed: () => _openBulkCreate(provider),
          icon: Icons.library_add_rounded,
          color: Colors.teal,
          tooltip: 'Bulk Create Signatory Layers',
        ),
      if (provider.hasCreatePermission)
        ActionButton(
          onPressed: () => _openCreate(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Signatory Layer',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        backgroundColor: actions.first.color,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(distance: 112, children: actions);
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 320.0 : constraints.maxWidth;
        return Consumer<SignatoryLayersProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: width,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.filterStatus,
            utilsError: provider.filterError,
            skeletonItemCount: 1,
            onReset: () {
              _resetSearchText();
              provider.resetFilters();
            },
            children: [
              EntityFilterDropdown<SignatoryLayerDepartmentModel>(
                isDense: true,
                width: width,
                label: 'Signatory Department',
                icon: Icons.account_tree_outlined,
                defaultValue: 'All Departments',
                items: provider.filterDepartments,
                displayText: (department) => department.displayLabel,
                idOf: (department) => department.id,
                selectedId: provider.selectedDepartmentId,
                searchController: _departmentSearchController,
                hasMore: provider.filterDepartmentsHasMore,
                isLoadingMore: provider.filterDepartmentsLoadingMore,
                onLoadMore: provider.loadMoreFilterDepartments,
                onChanged: (value) {
                  provider.selectDepartment(value as int?);
                  _departmentSearchController.clear();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _message(String message) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _empty(SignatoryLayersProvider provider) {
    final isLayers = provider.step == SignatoryLayerStep.layers;
    final filtered =
        _searchController.text.isNotEmpty ||
        provider.selectedDepartmentId != null;
    final subject = switch (provider.step) {
      SignatoryLayerStep.company => 'Companies',
      SignatoryLayerStep.location => 'Locations',
      SignatoryLayerStep.leaveType => 'Leave Types',
      SignatoryLayerStep.layers => 'Signatory Layers',
    };
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                filtered ? Icons.search_off_rounded : Icons.layers_outlined,
                size: 62,
              ),
              const SizedBox(height: 12),
              Text(filtered ? 'No Results Found' : 'No $subject Found'),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'Try adjusting your search${isLayers ? ' or filter' : ''}.'
                    : isLayers
                    ? 'No signatory layers are set up for this leave type at '
                          'this location yet.'
                    : 'There is nothing to choose from here.',
                textAlign: TextAlign.center,
              ),
              if (!filtered && isLayers && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _openCreate(provider),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create Layer'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openBulkCreate(provider),
                      icon: const Icon(Icons.library_add_rounded),
                      label: const Text('Bulk Create'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable row in the Company / Location / Leave Type steps.
class _StepItemCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final VoidCallback onTap;

  const _StepItemCard({
    required this.icon,
    required this.title,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 12,
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.primaryColor.withAlpha(30),
                foregroundColor: AppTheme.primaryColor,
                child: Icon(icon),
              ),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ?trailing,
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

/// One layer: level, department, first signatory (+ a badge that opens the
/// rest) and creation date, with a menu of the actions the user may take.
class SignatoryLayerListCard extends StatelessWidget {
  final SignatoryLayerListItemModel layer;
  final VoidCallback onTap;
  final VoidCallback onViewSignatories;
  final VoidCallback? onEdit;
  final VoidCallback? onHistory;
  final VoidCallback? onDelete;

  const SignatoryLayerListCard({
    super.key,
    required this.layer,
    required this.onTap,
    required this.onViewSignatories,
    this.onEdit,
    this.onHistory,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = onEdit != null || onHistory != null || onDelete != null;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 12, hasMenu ? 0 : 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        SignatoryLayerBadge(layer: layer.layer),
                        Expanded(child: _departmentText(theme)),
                      ],
                    ),
                    _signatoriesRow(theme),
                    TitleValueText(
                      title: 'Created:',
                      value: formatLayerDate(layer.createdAt),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              if (hasMenu)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        onEdit?.call();
                      case 'history':
                        onHistory?.call();
                      case 'delete':
                        onDelete?.call();
                    }
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (onHistory != null)
                      const PopupMenuItem(
                        value: 'history',
                        child: Text('View History'),
                      ),
                    if (onDelete != null)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _departmentText(ThemeData theme) {
    final department = layer.department;
    if (department == null) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: OutlinedChip(
          label: '$allDepartmentsLabel / Unassigned',
          color: Colors.blueGrey,
        ),
      );
    }
    return Text(
      department.name,
      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  Widget _signatoriesRow(ThemeData theme) {
    if (layer.signatories.isEmpty) {
      return Text('No signatories assigned', style: theme.textTheme.labelLarge);
    }
    final first = layer.signatories.first;
    final remaining =
        math.max(layer.signatoryCount, layer.signatories.length) - 1;
    return Row(
      spacing: 6,
      children: [
        Flexible(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: Colors.blueGrey.withAlpha(40),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  const Icon(Icons.person_outline_rounded, size: 16),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        style: theme.textTheme.labelLarge,
                        children: [
                          TextSpan(
                            text: first.name.isEmpty
                                ? first.employeeId
                                : first.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (first.designation.isNotEmpty)
                            TextSpan(text: ' (${first.designation})'),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (remaining > 0)
          Tooltip(
            message: 'Tap to view all signatories',
            child: InkWell(
              onTap: onViewSignatories,
              customBorder: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    side: BorderSide(color: AppTheme.primaryColor.withAlpha(120)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    '+$remaining more',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
