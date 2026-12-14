import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../providers/permissionProviders/role_access_log_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/audit_history_timeline_list.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/role_utils.dart';

/// Who changed access recently, across the whole permission module. Opened
/// from Role Management.
class RoleAccessLogScreen extends StatefulWidget {
  const RoleAccessLogScreen({super.key});

  @override
  State<RoleAccessLogScreen> createState() => _RoleAccessLogScreenState();
}

class _RoleAccessLogScreenState extends State<RoleAccessLogScreen> {
  static const Duration _typingDelay = Duration(milliseconds: 800);

  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _actorController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _actorDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<RoleAccessLogProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchEntries();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _actorController.dispose();
    _searchDebounce?.cancel();
    _actorDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<RoleAccessLogProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.refreshList();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_typingDelay, () {
      if (mounted) context.read<RoleAccessLogProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<RoleAccessLogProvider>().handleSearch('');
  }

  void _onActorChanged(String value) {
    _actorDebounce?.cancel();
    _actorDebounce = Timer(_typingDelay, () {
      if (mounted) context.read<RoleAccessLogProvider>().setActor(value);
    });
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _actorDebounce?.cancel();
    _searchController.clear();
    _actorController.clear();
    setState(() {});
    context.read<RoleAccessLogProvider>().resetFilters();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoleAccessLogProvider>();

    return AppShell(
      currentRoute: AppRoutes.roleManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.entries.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages,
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
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back to role management',
                  onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                title: 'Access Change Log',
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search role, feature or action...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                      suffixIcon: IconButton(
                        tooltip: 'Access Log Filters',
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
                ),
              ),
              ..._body(provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(RoleAccessLogProvider provider) {
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
      ),
    ];
    Widget fill(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: child);

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (!provider.hasViewPermission) {
      return [
        fill(
          NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.rolePermissions,
              PermissionAction.auditViewModel,
            ),
          ),
        ),
      ];
    }
    return switch (provider.listStatus) {
      DataUiStatus.initial => const [],
      DataUiStatus.loading => skeleton,
      DataUiStatus.error => [
        fill(
          RoleMessageView(
            icon: Icons.error_outline_rounded,
            message: provider.listError ?? 'Failed to load the access log',
            onAction: provider.refreshList,
          ),
        ),
      ],
      DataUiStatus.empty => [
        fill(
          RoleMessageView(
            icon: Icons.inbox_outlined,
            message: provider.hasActiveFilters
                ? 'No access changes match these filters.'
                : 'No access changes recorded yet.',
            actionLabel: 'Clear filters',
            onAction: provider.hasActiveFilters ? _resetFilters : null,
          ),
        ),
      ],
      DataUiStatus.loaded => [
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 8),
          sliver: SliverList.builder(
            itemCount: provider.entries.length,
            itemBuilder: (context, index) {
              final entry = provider.entries[index];
              // The key keeps an open card open only for its own entry.
              return AccessLogCard(key: ValueKey(entry.id), entry: entry);
            },
          ),
        ),
      ],
    };
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<RoleAccessLogProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: filterWidth,
            maxHeight: constraints.maxHeight,
            utilsStatus: DataUiStatus.loaded,
            onReset: _resetFilters,
            children: [
              EntityFilterDropdown<String>(
                isDense: true,
                width: filterWidth,
                label: 'Action',
                icon: Icons.bolt_outlined,
                defaultValue: 'All Actions',
                items: RoleAccessLogProvider.actionLabels.keys.toList(),
                displayText: (v) => RoleAccessLogProvider.actionLabels[v] ?? v,
                idOf: (v) => v,
                selectedId: provider.actionFilter,
                onChanged: (v) => provider.selectAction(v as String?),
              ),
              CustomTextFormField(
                controller: _actorController,
                label: 'Changed By',
                hint: 'Name of who changed it...',
                isDense: true,
                prefixIcon: const Icon(Icons.person_search_outlined),
                onChanged: (v) => _onActorChanged(v ?? ''),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One change in the log: what happened, who did it and when. The field
/// changes, when there are any, open under it as they do in audit history.
class AccessLogCard extends StatelessWidget {
  final AuditHistoryEntry entry;

  const AccessLogCard({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (entry.action) {
      'GRANT' => roleSuccessColor,
      'REVOKE' => roleWarningColor,
      'DENY' => AppTheme.dangerColor,
      'ASSIGN' => AppTheme.primaryColor,
      _ => Colors.blueGrey,
    };
    final ip = entry.ipAddress;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        GenericChip(
          label: entry.actionDisplay ?? entry.action ?? 'Change',
          color: color,
        ),
        Text(
          entry.summary ?? entry.operation ?? '',
          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
    final subtitle = Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        [
          entry.performedBy ?? 'System',
          roleDateTime(entry.timestamp),
          if (ip != null && ip != 'Unknown') ip,
        ].join(' · '),
        style: theme.textTheme.labelMedium,
      ),
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: entry.changesMade.isEmpty
          ? ListTile(title: title, subtitle: subtitle)
          : ExpansionTile(
              shape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              title: title,
              subtitle: subtitle,
              childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              children: [AuditHistoryChangesTable(changes: entry.changesMade)],
            ),
    );
  }
}
