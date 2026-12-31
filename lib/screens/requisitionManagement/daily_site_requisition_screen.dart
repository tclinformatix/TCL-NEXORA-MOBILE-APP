import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/requisitionManagement/daily_site_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../providers/requisitionManagementProviders/daily_site_requisition_provider.dart';
import '../../routes/app_navigation.dart';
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
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'details/requisition_details_common.dart';
import 'modals/daily_site_modals.dart';
import 'modals/sheet_export_modal.dart';
import 'utils/daily_site_widgets.dart';
import 'utils/requisition_day_bar.dart';
import 'utils/requisition_widgets.dart';

/// Daily Site Requisitions (`daily-site-requisitions`): the requisition lines
/// on one day's sheet, by project and header type, with what has been paid and
/// approved against each.
class DailySiteRequisitionScreen extends StatefulWidget {
  const DailySiteRequisitionScreen({super.key});

  @override
  State<DailySiteRequisitionScreen> createState() =>
      _DailySiteRequisitionScreenState();
}

class _DailySiteRequisitionScreenState
    extends State<DailySiteRequisitionScreen> {
  final _search = TextEditingController();
  late final DebouncedSearchController _projectSearch;
  Timer? _searchDebounce;

  /// The projects the user has shut; the rest are open.
  final Set<String> _collapsed = {};

  DailySiteRequisitionProvider get _provider =>
      context.read<DailySiteRequisitionProvider>();

  @override
  void initState() {
    super.initState();
    _projectSearch = DebouncedSearchController(
      (query) => _provider.searchProjects(query),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // A link from a day's top sheet names the day.
      final day = ModalRoute.of(context)?.settings.arguments;
      final provider = _provider;
      provider.resetDataAndState();
      // Back navigation returning here brings the day and filters back; any
      // other visit starts on today.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({'project': _projectSearch}),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _search.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {'project': _projectSearch});
        setState(() {});
      } else if (day is String) {
        provider.openOn(day);
      }
      await _load(provider);
    });
  }

  Future<void> _load(
    DailySiteRequisitionProvider provider, {
    bool force = false,
  }) async {
    await provider.checkPermissions(context);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    await provider.fetchSheet();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    _projectSearch.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) _provider.handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _search.clear();
    _searchDebounce?.cancel();
    setState(() {});
    _provider.handleSearch('');
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openRequisition(String id) => AppRoutes.navigatorKey.currentState
      ?.pushNamed(AppRoutes.requisitionDetails, arguments: id);

  Future<void> _add() async {
    final provider = _provider;
    final companyId = provider.company?.id;
    if (companyId == null) return;
    await showRequisitionSheet<void>(
      context,
      DailySiteAddModal(
        repository: provider.repository,
        companyId: companyId,
        headerTypes: provider.headerTypes,
        onSave: provider.addLine,
      ),
    );
  }

  Future<void> _edit(DailySiteLine line) {
    final provider = _provider;
    return showRequisitionSheet<void>(
      context,
      DailySiteEditModal(
        line: line,
        onSave: (data) => provider.updateLine(line.id, data),
      ),
    );
  }

  Future<void> _delete(DailySiteLine line) async {
    final provider = _provider;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Remove From Sheet',
        subtitle:
            'Remove ${line.title} (${line.requisitionNo}) from the '
            '${requisitionDate(provider.day)} sheet?',
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (confirmed == true) await provider.deleteLine(line.id);
  }

  Future<void> _deleteSelected() async {
    final provider = _provider;
    final lines = provider.selectedLines;
    final totals = DailySiteTotals.of(lines);
    final projects = provider.selectedProjectCount;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete ${lines.length} line${lines.length == 1 ? '' : 's'}',
        subtitle:
            'They come off the ${requisitionDate(provider.day)} sheet for '
            '$projects project${projects == 1 ? '' : 's'}: '
            '${requisitionMoney(totals.amount)}'
            '${totals.paid > 0 ? ', of which ${requisitionMoney(totals.paid)} is already paid' : ''}.',
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (confirmed == true) await provider.deleteSelected();
  }

  Future<void> _export() async {
    final provider = _provider;
    final project = provider.selectedProjectCode;
    final format = await SheetExportModal.show(
      context,
      title: 'Export Daily Site Sheet',
      scope:
          '${requisitionDate(provider.day)} · '
          '${project == null ? 'All Projects' : 'Project $project'} · '
          'every header type',
    );
    if (format != null) await provider.export(format);
  }

  void _openHistory(DailySiteLine line) {
    final provider = _provider;
    showRequisitionSheet<void>(
      context,
      ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistory(line.id),
          title: 'Line History',
          moduleHeaderWidget: requisitionHistoryHeader(context, line.title),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  void _openModelHistory() {
    showRequisitionSheet<void>(
      context,
      const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.dailySiteModelHistory,
        fallbackModelName: 'Daily Site Requisition Line',
        backend: BackendSource.erp,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DailySiteRequisitionProvider>();
    final ready =
        provider.hasViewPermission &&
        provider.utilsStatus == DataUiStatus.loaded;
    final selecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.dailySiteRequisitions,
      endDrawer: _buildFilters(),
      floatingActionButton: !ready || provider.isBusy
          ? null
          : selecting
          ? _bulkBar(provider)
          : _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: () => _load(provider, force: true),
          child: CustomScrollView(
            key: const PageStorageKey('daily_site_requisitions'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: selecting
                    ? '${provider.selectedCount} Selected'
                    : 'Daily Site Requisitions',
                subtitle: selecting ? null : provider.company?.companyName,
                actions: selecting || !ready || !provider.canOpenSummarizer
                    ? null
                    : [
                        IconButton(
                          tooltip: 'Requisition Summarizer',
                          onPressed: () => AppNavigation.switchTo(
                            AppRoutes.requisitionSummarizer,
                            args: provider.date,
                          ),
                          icon: const Icon(Icons.summarize_rounded),
                        ),
                      ],
                appBarBottomWidget: !ready
                    ? null
                    : PreferredSize(
                        preferredSize: Size.fromHeight(
                          116 + (selecting ? selectionModeBarHeight : 0),
                        ),
                        child: _toolbar(context, provider),
                      ),
              ),
              if (provider.isExporting)
                const SliverToBoxAdapter(child: LinearProgressIndicator()),
              ..._buildBody(provider),
            ],
          ),
        ),
      ),
    );
  }

  /// The day, the search and, while selecting, the select-all row.
  Widget _toolbar(BuildContext context, DailySiteRequisitionProvider provider) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RequisitionDayBar(
          day: provider.day,
          isToday: provider.isToday,
          onShift: provider.shiftDate,
          onPick: (day) => provider.selectDate(requisitionApiDate(day)),
          onToday: () => provider.selectDate(provider.today),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: CustomTextFormField(
            controller: _search,
            hint: 'Search number, project, header type...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffix: _search.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: _clearSearch,
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
            suffixIcon: IconButton(
              tooltip: 'Daily Site Filters',
              onPressed: () => Scaffold.of(context).openEndDrawer(),
              icon: Badge(
                isLabelVisible: provider.activeFilterCount > 0,
                label: Text('${provider.activeFilterCount}'),
                child: const Icon(Icons.filter_alt_rounded),
              ),
            ),
            onChanged: (v) => _onSearchChanged(v ?? ''),
            maxLines: 1,
          ),
        ),
        if (provider.isSelectionMode)
          SelectionModeBar(
            selectedCount: provider.selectedCount,
            selectableCount: provider.lines.length,
            allSelected: provider.allSelected,
            onToggleSelectAll: provider.toggleSelectAll,
            onCancel: provider.exitSelectionMode,
          ),
      ],
    );
  }

  List<Widget> _buildBody(DailySiteRequisitionProvider provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 5, itemHeight: 140),
    );
    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;
    Widget failed(String? message, VoidCallback retry) =>
        requisitionMessageSliver(
          RequisitionMessage(
            icon: Icons.error_outline_rounded,
            text: message ?? 'Something went wrong',
            onRetry: retry,
          ),
        );

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.dailySiteRequisitions,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [failed(provider.utilsError, () => _load(provider, force: true))];
    }

    return switch (provider.status) {
      DataUiStatus.initial || DataUiStatus.loading => const [skeleton],
      DataUiStatus.error => [failed(provider.error, provider.fetchSheet)],
      DataUiStatus.empty => [
        requisitionMessageSliver(
          RequisitionMessage(
            icon: Icons.receipt_long_rounded,
            text: provider.hasActiveFilters
                ? 'No lines match these filters.'
                : 'Nothing is on the ${requisitionDate(provider.day)} sheet.',
          ),
        ),
      ],
      _ => _sheet(provider),
    };
  }

  List<Widget> _sheet(DailySiteRequisitionProvider provider) {
    final projects = provider.projects;
    return [
      SliverPadding(
        padding: const EdgeInsets.only(top: 4, bottom: 88),
        sliver: SliverList.builder(
          itemCount: projects.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return DailySiteSummaryCard(
                projectCount: projects.length,
                lineCount: provider.lines.length,
                totals: provider.totals,
              );
            }
            final project = projects[index - 1];
            return DailySiteProjectBlock(
              key: ValueKey(project.id),
              project: project,
              initiallyExpanded: !_collapsed.contains(project.id),
              onExpansionChanged: (expanded) => expanded
                  ? _collapsed.remove(project.id)
                  : _collapsed.add(project.id),
              isSelectionMode: provider.isSelectionMode,
              selected: provider.projectSelection(project),
              onToggleSelected: () => provider.toggleProject(project),
              lineBuilder: (line) => _line(provider, line),
            );
          },
        ),
      ),
    ];
  }

  Widget _line(DailySiteRequisitionProvider provider, DailySiteLine line) {
    final requisitionId = line.requisitionId;
    return DailySiteLineRow(
      key: ValueKey(line.id),
      line: line,
      isSelectionMode: provider.isSelectionMode,
      isSelected: provider.isSelected(line.id),
      onToggleSelected: () => provider.toggleSelection(line.id),
      onRangeSelect: () =>
          provider.selectRangeTo(provider.lines, line, idOf: (l) => l.id),
      onLongPress: provider.isSelectionMode || !provider.canSelect
          ? null
          : () => provider.enterSelectionMode(line.id),
      onOpen: requisitionId == null
          ? null
          : () => _openRequisition(requisitionId),
      menu: _lineMenu(provider, line),
    );
  }

  Widget? _lineMenu(DailySiteRequisitionProvider provider, DailySiteLine line) {
    final actions = <(IconData, String, VoidCallback)>[
      if (provider.hasUpdatePermission)
        (Icons.edit_rounded, 'Edit', () => _edit(line)),
      if (provider.hasAuditViewPermission)
        (Icons.history_rounded, 'View History', () => _openHistory(line)),
      if (provider.hasDeletePermission)
        (Icons.delete_outline_rounded, 'Remove', () => _delete(line)),
    ];
    if (actions.isEmpty) return null;

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Line actions',
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final (icon, label, action) in actions)
          PopupMenuItem(
            value: action,
            child: Row(
              spacing: 12,
              children: [Icon(icon, size: 20), Text(label)],
            ),
          ),
      ],
    );
  }

  Widget? _buildFab(DailySiteRequisitionProvider provider) => requisitionFab([
    if (provider.hasAuditViewModelPermission)
      (
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'View All Sheet History',
        onPressed: _openModelHistory,
      ),
    if (provider.hasExportPermission &&
        provider.projects.isNotEmpty &&
        !provider.isExporting)
      (
        icon: Icons.download_rounded,
        color: Colors.teal,
        tooltip: 'Export Sheet',
        onPressed: _export,
      ),
    if (provider.canSelect)
      (
        icon: Icons.checklist_rounded,
        color: Colors.indigo,
        tooltip: 'Select Lines',
        onPressed: provider.enterSelectionMode,
      ),
    if (provider.hasCreatePermission)
      (
        icon: Icons.add_rounded,
        color: AppTheme.primaryColor,
        tooltip: "Add to Today's Sheet",
        onPressed: _add,
      ),
  ]);

  Widget _bulkBar(DailySiteRequisitionProvider provider) => BulkActionBar(
    actions: [
      ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.dangerColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        ),
        onPressed: provider.hasSelection ? _deleteSelected : null,
        icon: const Icon(Icons.delete_outline_rounded, size: 18),
        label: Text('Delete (${provider.selectedCount})'),
      ),
    ],
  );

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<DailySiteRequisitionProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: width,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 2,
            onReset: () {
              _searchDebounce?.cancel();
              provider.resetFilters();
              setState(() {
                _search.clear();
                _projectSearch.clear();
              });
            },
            children: [
              EntityFilterDropdown<RequisitionProjectOption>(
                label: 'Project',
                icon: Icons.work_outline_rounded,
                isDense: true,
                width: width,
                defaultValue: 'All Projects',
                items: provider.projectOptions.items,
                displayText: (p) => '${p.label} (${p.id})',
                idOf: (p) => p.id,
                selectedId: provider.selectedProjectCode,
                searchController: _projectSearch,
                searchHint: 'Search projects',
                hasMore: provider.projectOptions.hasMore,
                isLoadingMore: provider.projectOptions.isLoadingMore,
                onLoadMore: provider.loadMoreProjects,
                onChanged: (id) => provider.selectProject(id as String?),
              ),
              EntityFilterDropdown<MapEntry<String, String>>(
                label: 'Header Type',
                icon: Icons.category_outlined,
                isDense: true,
                width: width,
                defaultValue: 'All Header Types',
                items: provider.headerTypes.entries.toList(growable: false),
                displayText: (e) => e.value,
                idOf: (e) => e.key,
                selectedId: provider.selectedHeaderType,
                onChanged: (id) => provider.selectHeaderType(id as String?),
              ),
            ],
          ),
        );
      },
    );
  }
}
