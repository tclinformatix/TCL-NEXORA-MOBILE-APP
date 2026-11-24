import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/reports/report_catalogue_models.dart';
import '../../providers/reportProviders/report_catalogue_provider.dart';
import '../../repositories/reportRepositories/report_catalogue_repository.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';

typedef ReportCatalogueSelection =
    void Function(BuildContext context, ReportCatalogueItem report);

/// Reusable, API-driven catalogue for any feature's grouped reports list.
class ReportCatalogueScreen extends StatelessWidget {
  final String title;
  final String currentRoute;
  final String permissionFeature;
  final String catalogueEndpoint;
  final BackendSource backend;
  final ReportCatalogueSelection? onReportSelected;

  /// Shows part of the catalogue only (see [ReportCatalogueProvider.reportFilter]).
  final bool Function(ReportCatalogueItem report)? reportFilter;

  const ReportCatalogueScreen({
    super.key,
    required this.title,
    required this.currentRoute,
    required this.permissionFeature,
    required this.catalogueEndpoint,
    required this.backend,
    this.onReportSelected,
    this.reportFilter,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ReportCatalogueProvider(
        repository: context.read<ReportCatalogueRepository>(),
        permissionFeature: permissionFeature,
        catalogueEndpoint: catalogueEndpoint,
        backend: backend,
        reportFilter: reportFilter,
      ),
      child: _ReportCatalogueView(
        title: title,
        currentRoute: currentRoute,
        permissionFeature: permissionFeature,
        onReportSelected: onReportSelected,
      ),
    );
  }
}

class _ReportCatalogueView extends StatefulWidget {
  final String title;
  final String currentRoute;
  final String permissionFeature;
  final ReportCatalogueSelection? onReportSelected;

  const _ReportCatalogueView({
    required this.title,
    required this.currentRoute,
    required this.permissionFeature,
    required this.onReportSelected,
  });

  @override
  State<_ReportCatalogueView> createState() => _ReportCatalogueViewState();
}

class _ReportCatalogueViewState extends State<_ReportCatalogueView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool force = false}) async {
    final provider = context.read<ReportCatalogueProvider>();
    if (!force) provider.resetDataAndState();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchCatalogue(force: force);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportCatalogueProvider>();
    return AppShell(
      currentRoute: widget.currentRoute,
      child: RefreshIndicator(
        onRefresh: () => _load(force: true),
        child: CustomScrollView(
          // AppShell swaps its body for a "Loading permissions..." spinner
          // whenever permissions reload (every new AppShell, such as the one
          // of a report opened from here, forces that), which disposes this
          // scroll view. PageStorage keeps the offset so it is restored.
          key: PageStorageKey('report_catalogue_${widget.currentRoute}'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            CustomSliverAppBar(
              title: widget.title,
              subtitle: provider.catalogueStatus == DataUiStatus.loaded
                  ? '${provider.reportCount} ${provider.reportCount == 1 ? 'report' : 'reports'}'
                  : null,
              floating: true,
              pinned: true,
            ),
            ..._buildBody(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(ReportCatalogueProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.catalogueStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 5, itemHeight: 150),
        ),
      ];
    }
    if (provider.permissionStatus == DataUiStatus.error) {
      return [
        _CatalogueMessage(
          icon: Icons.gpp_bad_outlined,
          title: 'Unable to verify access',
          message:
              provider.permissionError ?? 'Failed to verify report access.',
          actionLabel: 'Try again',
          onAction: () => _load(force: true),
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
    if (provider.catalogueStatus == DataUiStatus.error) {
      return [
        _CatalogueMessage(
          icon: Icons.error_outline_rounded,
          title: 'Unable to load reports',
          message:
              provider.catalogueError ??
              'Failed to load the reports catalogue.',
          actionLabel: 'Try again',
          onAction: () => provider.fetchCatalogue(force: true),
        ),
      ];
    }
    if (provider.catalogueStatus == DataUiStatus.empty) {
      return const [
        _CatalogueMessage(
          icon: Icons.description_outlined,
          title: 'No reports available',
          message: 'There are no reports in this catalogue yet.',
        ),
      ];
    }
    if (provider.catalogueStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        sliver: SliverList.separated(
          itemCount: provider.groups.length,
          separatorBuilder: (_, __) => const SizedBox(height: 24),
          itemBuilder: (context, index) => _ReportGroupSection(
            group: provider.groups[index],
            onReportSelected: widget.onReportSelected,
          ),
        ),
      ),
    ];
  }
}

class _ReportGroupSection extends StatelessWidget {
  final ReportCatalogueGroup group;
  final ReportCatalogueSelection? onReportSelected;

  const _ReportGroupSection({
    required this.group,
    required this.onReportSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: ShapeDecoration(
                color: colorScheme.primaryContainer,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Icon(
                _reportIcon(group.icon),
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (group.description.isNotEmpty) ...[
                    // const SizedBox(height: 4),
                    Text(
                      group.description,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (group.reports.isNotEmpty) ...[
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1050
                  ? 3
                  : constraints.maxWidth >= 680
                  ? 2
                  : 1;
              const spacing = 12.0;
              final width =
                  (constraints.maxWidth - (columns - 1) * spacing) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final report in group.reports)
                    SizedBox(
                      width: width,
                      child: _ReportCatalogueCard(
                        report: report,
                        onTap: onReportSelected == null
                            ? null
                            : () => onReportSelected!(context, report),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _ReportCatalogueCard extends StatelessWidget {
  final ReportCatalogueItem report;
  final VoidCallback? onTap;

  const _ReportCatalogueCard({required this.report, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: ShapeDecoration(
                      color: AppTheme.primaryColor.withAlpha(24),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Icon(
                      _reportIcon(report.icon),
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (report.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            report.subtitle,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                      ],
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: Theme.of(context).textTheme.bodyMedium?.fontSize,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),

              if (report.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  report.description,
                  style: Theme.of(context).textTheme.labelLarge,
                  maxLines: 8,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogueMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _CatalogueMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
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
                  icon: const Icon(Icons.refresh_rounded),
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

IconData _reportIcon(String? value) {
  final key = value?.toLowerCase() ?? '';
  if (key.contains('wallet') || key.contains('money')) {
    return Icons.account_balance_wallet_outlined;
  }
  if (key.contains('dollar') || key.contains('cash')) {
    return Icons.monetization_on_outlined;
  }
  if (key.contains('chart') || key.contains('graph')) {
    return Icons.insert_chart_outlined_rounded;
  }
  if (key.contains('calendar')) return Icons.calendar_month_outlined;
  if (key.contains('clock') || key.contains('time')) {
    return Icons.schedule_outlined;
  }
  if (key.contains('user') || key.contains('employee')) {
    return Icons.people_alt_outlined;
  }
  if (key.contains('clipboard') || key.contains('list')) {
    return Icons.assignment_outlined;
  }
  return Icons.description_outlined;
}
