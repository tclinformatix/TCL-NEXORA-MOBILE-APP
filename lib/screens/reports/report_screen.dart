import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/permission_models.dart';
import '../../models/reports/report_catalogue_models.dart';
import '../../models/reports/report_models.dart';
import '../../providers/reportProviders/report_provider.dart';
import '../../repositories/reportRepositories/report_catalogue_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/reports/report_sections.dart';
import '../../widgets/reports/report_sliver_table.dart';
import '../app_shell.dart';

class ReportScreen extends StatelessWidget {
  final ReportCatalogueItem report;
  final String currentRoute;
  final String permissionFeature;
  final int? companyId;

  /// For a backend with its own company ids: the HRM company to find there,
  /// used when [companyId] is not given.
  final String? companyReference;
  final String utilsEndpoint;
  final String previewEndpoint;
  final String pdfEndpoint;
  final String excelEndpoint;
  final BackendSource backend;

  /// Needed by reports with server-searched (`remote`) filters.
  final String Function(String path)? lookupEndpoint;

  /// The permission that unlocks PDF and Excel: `export`, except in a module
  /// that has no such action and lets whoever may view download.
  final String exportAction;

  const ReportScreen({
    super.key,
    required this.report,
    required this.currentRoute,
    required this.permissionFeature,
    required this.companyId,
    this.companyReference,
    required this.utilsEndpoint,
    required this.previewEndpoint,
    required this.pdfEndpoint,
    required this.excelEndpoint,
    required this.backend,
    this.lookupEndpoint,
    this.exportAction = PermissionAction.export,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ReportProvider(
        repository: context.read<ReportCatalogueRepository>(),
        reportDefinition: report,
        permissionFeature: permissionFeature,
        utilsEndpoint: utilsEndpoint,
        previewEndpoint: previewEndpoint,
        pdfEndpoint: pdfEndpoint,
        excelEndpoint: excelEndpoint,
        backend: backend,
        lookupEndpoint: lookupEndpoint,
        exportAction: exportAction,
      ),
      child: _ReportView(
        report: report,
        currentRoute: currentRoute,
        permissionFeature: permissionFeature,
        companyId: companyId,
        companyReference: companyReference,
      ),
    );
  }
}

class _ReportView extends StatefulWidget {
  final ReportCatalogueItem report;
  final String currentRoute;
  final String permissionFeature;
  final int? companyId;
  final String? companyReference;

  const _ReportView({
    required this.report,
    required this.currentRoute,
    required this.permissionFeature,
    required this.companyId,
    required this.companyReference,
  });

  bool get hasCompany => companyId != null || companyReference != null;

  @override
  State<_ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<_ReportView> {
  final _searchController = TextEditingController();
  final Map<String, TextEditingController> _filterControllers = {};
  // One long-lived search controller per dropdown: they must outlive the
  // filter drawer, which is disposed on close (see EntityFilterDropdown).
  final _companySearchController = TextEditingController();
  final Map<String, TextEditingController> _selectSearchControllers = {};
  Timer? _searchDebounce;
  Timer? _filterDebounce;

  Iterable<ReportFilterDefinition> get _drawerFilters =>
      widget.report.filters.where((filter) {
        final key = filter.key.toLowerCase();
        final source = filter.source?.toLowerCase();
        return key != 'search' &&
            key != 'company' &&
            key != 'company_id' &&
            source != 'companies';
      });

  @override
  void initState() {
    super.initState();
    for (final filter in _drawerFilters) {
      if (filter.type == 'date' || filter.type == 'text') {
        _filterControllers[filter.key] = TextEditingController(
          text: filter.defaultDate,
        );
      } else if (filter.type.toLowerCase() == 'multiselect') {
        // Chosen from the utils' list, so it is searched here.
        _selectSearchControllers[filter.key] = TextEditingController();
      } else if (filter.type.toLowerCase() == 'select') {
        _selectSearchControllers[filter.key] = filter.isRemote
            ? DebouncedSearchController((query) {
                if (mounted) {
                  context.read<ReportProvider>().searchLookup(filter, query);
                }
              })
            : TextEditingController();
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _filterDebounce?.cancel();
    _searchController.dispose();
    for (final controller in _filterControllers.values) {
      controller.dispose();
    }
    _companySearchController.dispose();
    for (final controller in _selectSearchControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _initialize() async {
    if (!widget.hasCompany) return;
    await context.read<ReportProvider>().initialize(
      context: context,
      companyId: widget.companyId,
      companyReference: widget.companyReference,
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<ReportProvider>();
    if (provider.companyId == null) return _initialize();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchUtils(force: true),
      provider.fetchPreview(force: true),
    ]);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 700), () {
      if (mounted) context.read<ReportProvider>().setSearch(value);
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<ReportProvider>().setSearch('');
  }

  Future<void> _resetFilters() async {
    _searchDebounce?.cancel();
    _filterDebounce?.cancel();
    _searchController.clear();
    _resetFilterControllers();
    setState(() {});
    await context.read<ReportProvider>().resetFilters();
  }

  /// Text filters go empty and date filters back to their defaults.
  void _resetFilterControllers() {
    for (final filter in _drawerFilters) {
      _filterControllers[filter.key]?.text = filter.defaultDate ?? '';
    }
  }

  Future<void> _onCompanyChanged(Object? value) async {
    final provider = context.read<ReportProvider>();
    final companyId = ReportProvider.parseCompanyId(value);
    if (companyId == null || companyId == provider.companyId) return;

    _searchDebounce?.cancel();
    _filterDebounce?.cancel();
    _searchController.clear();
    _resetFilterControllers();
    setState(() {});
    await provider.selectCompany(companyId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final hasSearch = widget.report.hasSearchFilter;
    return AppShell(
      currentRoute: widget.currentRoute,
      endDrawer: _buildFilters(provider),
      child: Builder(
        builder: (scaffoldContext) => RefreshIndicator(
          onRefresh: _refresh,
          child: InfiniteScroll(
            list: provider.rows,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  leading: IconButton(
                    tooltip: 'Back to reports',
                    onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  title: provider.preview?.report ?? widget.report.title,
                  subtitle: provider.preview?.subTitle.isNotEmpty == true
                      ? provider.preview!.subTitle
                      : widget.report.subtitle.isEmpty
                      ? null
                      : widget.report.subtitle,
                  actions: [
                    if (!hasSearch)
                      IconButton(
                        tooltip: 'Report filters',
                        onPressed: () =>
                            Scaffold.of(scaffoldContext).openEndDrawer(),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                    if (provider.hasExportPermission)
                      _ExportMenu(provider: provider),
                  ],
                  appBarBottomWidget: hasSearch
                      ? PreferredSize(
                          preferredSize: const Size.fromHeight(
                            kToolbarHeight + 6,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                            child: CustomTextFormField(
                              controller: _searchController,
                              hint:
                                  widget.report.filters
                                      .where((filter) => filter.key == 'search')
                                      .firstOrNull
                                      ?.placeholder ??
                                  'Search report...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffix: _searchController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                              suffixIcon: IconButton(
                                tooltip: 'Report filters',
                                onPressed: () => Scaffold.of(
                                  scaffoldContext,
                                ).openEndDrawer(),
                                icon: Badge(
                                  isLabelVisible:
                                      provider.activeFilterCount > 0,
                                  label: Text('${provider.activeFilterCount}'),
                                  child: const Icon(Icons.filter_alt_rounded),
                                ),
                              ),
                              onChanged: (value) =>
                                  _onSearchChanged(value ?? ''),
                            ),
                          ),
                        )
                      : null,
                ),
                ..._body(provider, scaffoldContext),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "A", "A and B", "A, B, and C".
  String _joinLabels(List<String> labels) {
    if (labels.length <= 2) return labels.join(' and ');
    return '${labels.sublist(0, labels.length - 1).join(', ')}, '
        'and ${labels.last}';
  }

  List<Widget> _body(ReportProvider provider, BuildContext scaffoldContext) {
    const noCompany = [
      _ReportMessage(
        icon: Icons.apartment_outlined,
        title: 'Company unavailable',
        message: 'A company is required to load this report.',
      ),
    ];
    if (!widget.hasCompany) return noCompany;
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.previewStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
        ),
      ];
    }
    if (provider.permissionStatus == DataUiStatus.error) {
      return [
        _ReportMessage(
          icon: Icons.gpp_bad_outlined,
          title: 'Unable to verify access',
          message: provider.permissionError ?? 'Failed to verify access.',
          actionLabel: 'Try again',
          onAction: _initialize,
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              widget.permissionFeature,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    // The company is still being looked up, or could not be.
    if (provider.companyId == null) {
      return switch (provider.utilsStatus) {
        DataUiStatus.empty => noCompany,
        DataUiStatus.error => [
          _ReportMessage(
            icon: Icons.error_outline_rounded,
            title: 'Unable to load report',
            message: provider.utilsError ?? 'Failed to load your company.',
            actionLabel: 'Try again',
            onAction: _initialize,
          ),
        ],
        _ => const [
          SliverFillRemaining(
            child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
          ),
        ],
      };
    }
    final missing = provider.missingRequiredFilters;
    if (missing.isNotEmpty) {
      return [
        _ReportMessage(
          icon: Icons.filter_alt,
          title: 'Select filters to continue',
          message:
              'Choose ${_joinLabels(missing.map((f) => f.label).toList())} '
              'to run this report.',
          actionLabel: 'Open filters',
          actionIcon: Icons.filter_alt_rounded,
          onAction: () => Scaffold.of(scaffoldContext).openEndDrawer(),
        ),
      ];
    }
    if (provider.previewStatus == DataUiStatus.error) {
      return [
        _ReportMessage(
          icon: Icons.error_outline_rounded,
          title: 'Unable to load report',
          message:
              provider.previewError ?? 'Failed to load the report preview.',
          actionLabel: 'Try again',
          onAction: () => provider.fetchPreview(force: true),
        ),
      ];
    }
    if (provider.previewStatus == DataUiStatus.empty) {
      return const [
        _ReportMessage(
          icon: Icons.description_outlined,
          title: 'No report data',
          message: 'No data matched the selected report filters.',
        ),
      ];
    }
    final preview = provider.preview;
    if (preview == null) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    final detail = preview.detail;
    return [
      SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ReportSliverTable.maxWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: ReportSections(preview: preview),
            ),
          ),
        ),
      ),
      if (detail != null)
        ReportSliverTable(
          section: detail,
          list: provider.rows,
          pinTotals: preview.totalPages > 1,
        ),
    ];
  }

  Widget _buildFilters(ReportProvider provider) {
    final size = MediaQuery.sizeOf(context);
    return FeatureFilterDrawer(
      title: '${widget.report.title} Filters',
      width: (size.width * 0.85).clamp(280, 420).toDouble(),
      maxHeight: size.height,
      utilsStatus: provider.utilsStatus,
      utilsError: provider.utilsError,
      skeletonItemCount: _drawerFilters.length + 1,
      onReset: _resetFilters,
      children: [
        CompanyFilterDropdown<ReportFilterOption>(
          isDense: true,
          isRequired: true,
          searchController: _companySearchController,
          searchHint: 'Search company',
          filterLocally: true,
          items: provider.optionsFor('companies'),
          displayText: (company) => company.name,
          idOf: (company) => ReportProvider.parseCompanyId(company.id),
          selectedId: provider.companyId,
          onChanged: _onCompanyChanged,
          isLoading: provider.utilsStatus == DataUiStatus.loading,
        ),
        if (_drawerFilters.isNotEmpty) const Divider(height: 1),
        for (final filter in _drawerFilters) _filter(filter, provider),
      ],
    );
  }

  Widget _filter(ReportFilterDefinition filter, ReportProvider provider) {
    switch (filter.type.toLowerCase()) {
      case 'select':
        final locked = provider.isFilterLocked(filter);
        final lookup = filter.isRemote ? provider.lookupFor(filter.key) : null;
        final search = _selectSearchControllers[filter.key];
        return EntityFilterDropdown<ReportFilterOption>(
          isDense: true,
          isRequired: filter.isRequired,
          label: filter.label,
          defaultValue: filter.placeholder ?? 'All ${filter.label}',
          searchController: search,
          searchHint: 'Search ${filter.label}',
          filterLocally: lookup == null,
          items: locked
              ? const []
              : lookup?.items ?? provider.optionsFor(filter.source),
          displayText: (option) => option.displayName,
          idOf: (option) => option.id,
          selectedId: provider.filterValue(filter.key),
          onChanged: (value) => provider.setFilter(filter.key, value),
          enabled: !locked,
          disabledHint: locked
              ? 'Select ${provider.parentOf(filter)!.label} first'
              : null,
          isLoading: lookup != null
              ? provider.isLookupLoading(filter.key)
              : provider.utilsStatus == DataUiStatus.loading ||
                    (filter.dependsOn != null && provider.reloadingOptions),
          onOpen: lookup == null
              ? null
              : () => provider.openLookup(filter, search?.text ?? ''),
          hasMore: lookup?.hasMore ?? false,
          isLoadingMore: lookup?.isLoadingMore ?? false,
          onLoadMore: lookup == null
              ? null
              : () => provider.loadMoreLookup(filter),
        );
      case 'multiselect':
        final search = _selectSearchControllers[filter.key]!;
        final query = search.text.trim().toLowerCase();
        final all = provider.optionsFor(filter.source);
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: MultiSelectSearchableDropdown<ReportFilterOption>(
            isDense: true,
            isRequired: filter.isRequired,
            label: filter.label,
            hint: filter.placeholder ?? 'All ${filter.label}',
            searchHint: 'Search ${filter.label}',
            options: query.isEmpty
                ? all
                : all
                      .where(
                        (option) =>
                            option.displayName.toLowerCase().contains(query),
                      )
                      .toList(),
            selectedItems: provider.selectedOptions(filter),
            idOf: (option) => option.id,
            chipLabel: (option) => option.displayName,
            searchController: search,
            onSearchChanged: (_) => setState(() {}),
            isLoading: provider.utilsStatus == DataUiStatus.loading,
            onChanged: (options) => provider.setMultiFilter(filter, options),
            optionBuilder: (context, option, selected) => Text(
              option.displayName,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        );
      case 'boolean':
        return _BooleanFilterTile(
          label: filter.label,
          value: provider.booleanFilterValue(filter),
          onChanged: (value) => provider.setBooleanFilter(filter, value),
        );
      case 'date':
        final controller = _filterControllers[filter.key]!;
        final chosen = provider.filterValue(filter.key)?.toString();
        final selected = DateTime.tryParse(chosen ?? filter.defaultDate ?? '');
        return CustomTextFormField(
          controller: controller,
          label: filter.label,
          hint: filter.placeholder ?? 'Select date',
          isDense: true,
          isReadOnly: true,
          suffixIcon: chosen == null
              ? const Icon(Icons.calendar_today_outlined, size: 18)
              : IconButton(
                  tooltip: 'Clear ${filter.label}',
                  onPressed: () {
                    controller.text = filter.defaultDate ?? '';
                    provider.setFilter(filter.key, null);
                  },
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
          onTap: () => _pickDate(filter, provider, selected),
        );
      default:
        final controller = _filterControllers[filter.key];
        if (controller == null) return const SizedBox.shrink();
        return CustomTextFormField(
          controller: controller,
          label: filter.label,
          hint: filter.placeholder ?? filter.label,
          isDense: true,
          onChanged: (value) {
            _filterDebounce?.cancel();
            _filterDebounce = Timer(const Duration(milliseconds: 700), () {
              if (mounted) provider.setFilter(filter.key, value);
            });
          },
        );
    }
  }

  Future<void> _pickDate(
    ReportFilterDefinition filter,
    ReportProvider provider,
    DateTime? selected,
  ) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: selected ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final value = DateFormat('yyyy-MM-dd').format(picked);
    _filterControllers[filter.key]!.text = value;
    await provider.setDateFilter(filter, value);
  }
}

/// Label on the left, switch on the right — a `SwitchListTile` look, but only
/// the switch itself is tappable, not the whole row.
class _BooleanFilterTile extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _BooleanFilterTile({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ExportMenu extends StatelessWidget {
  final ReportProvider provider;

  const _ExportMenu({required this.provider});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Report actions',
      enabled:
          !provider.viewingPdf &&
          !provider.downloadingExcel &&
          provider.missingRequiredFilters.isEmpty,
      onSelected: (value) {
        if (value == 'pdf') provider.viewPdf();
        if (value == 'excel') provider.downloadExcel();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'pdf',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: provider.viewingPdf
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('View PDF'),
          ),
        ),
        PopupMenuItem(
          value: 'excel',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: provider.downloadingExcel
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.table_view_outlined),
            title: const Text('Download Excel'),
          ),
        ),
      ],
    );
  }
}

class _ReportMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  const _ReportMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon = Icons.refresh_rounded,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 52,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: onAction,
                  icon: Icon(actionIcon),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
