import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/requisitionManagement/requisition_models.dart';
import '../../providers/requisitionManagementProviders/requisition_item_history_provider.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/download_manager.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'details/requisition_details_common.dart';
import 'utils/requisition_widgets.dart';

/// Where else one item has been asked for in a project, and how much of it.
class RequisitionItemHistoryScreen extends StatelessWidget {
  final String itemId;
  final String itemName;
  final String? projectCode;

  const RequisitionItemHistoryScreen({
    super.key,
    required this.itemId,
    required this.itemName,
    this.projectCode,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => RequisitionItemHistoryProvider(
      repository: context.read<RequisitionRepository>(),
      downloadManager: context.read<DownloadManager>(),
      itemId: itemId,
      projectCode: projectCode,
    ),
    child: _ItemHistoryView(itemName: itemName),
  );
}

class _ItemHistoryView extends StatefulWidget {
  final String itemName;

  const _ItemHistoryView({required this.itemName});

  @override
  State<_ItemHistoryView> createState() => _ItemHistoryViewState();
}

class _ItemHistoryViewState extends State<_ItemHistoryView> {
  final _jumpController = TextEditingController();

  RequisitionItemHistoryProvider get _provider =>
      context.read<RequisitionItemHistoryProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _provider.load();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    super.dispose();
  }

  void _openFilters() {
    final provider = _provider;
    showFeatureFilterBottomSheet<void>(
      context,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) {
          final summary = provider.summary;
          Widget choice(
            String label,
            IconData icon,
            Map<String, String> choices,
            String? selected,
            void Function(String?) onChanged,
          ) => EntityFilterDropdown<MapEntry<String, String>>(
            label: label,
            icon: icon,
            isDense: true,
            defaultValue: 'All',
            items: choices.entries.toList(growable: false),
            displayText: (e) => e.value,
            idOf: (e) => e.key,
            selectedId: selected,
            onChanged: (id) => onChanged(id as String?),
          );

          return FeatureFilterBottomSheet(
            // The choices stay on screen while the results reload.
            utilsStatus: summary != null
                ? DataUiStatus.loaded
                : provider.summaryStatus,
            utilsError: provider.summaryError,
            onReset: provider.resetFilters,
            children: summary == null
                ? const []
                : [
                    choice(
                      'Status',
                      Icons.flag_outlined,
                      summary.statuses,
                      provider.status,
                      provider.selectStatus,
                    ),
                    if (summary.projectWorks.isNotEmpty)
                      choice(
                        'Project Work',
                        Icons.engineering_outlined,
                        summary.projectWorks,
                        provider.projectWorkId,
                        provider.selectProjectWork,
                      ),
                    if (summary.boqItems.isNotEmpty)
                      choice(
                        'BOQ Item',
                        Icons.list_alt_rounded,
                        summary.boqItems,
                        provider.boqItemId,
                        provider.selectBoqItem,
                      ),
                    if (summary.budgetItems.isNotEmpty)
                      choice(
                        'Budgeting Item',
                        Icons.account_balance_wallet_outlined,
                        summary.budgetItems,
                        provider.budgetItemId,
                        provider.selectBudgetItem,
                      ),
                    RequisitionDateField(
                      label: 'Created From',
                      isDense: true,
                      value: provider.dateFrom,
                      onChanged: provider.selectDateFrom,
                    ),
                    RequisitionDateField(
                      label: 'Created To',
                      isDense: true,
                      value: provider.dateTo,
                      onChanged: provider.selectDateTo,
                    ),
                  ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionItemHistoryProvider>();
    return Scaffold(
      bottomNavigationBar: provider.rows.isEmpty
          ? null
          : SafeArea(
              child: PaginationNavigationWidget(
                currentPage: provider.currentPage,
                totalPages: provider.totalPages,
                pageSize: provider.pageSize,
                onPageSizeChanged: provider.changePageSize,
                canGoPrevious: provider.currentPage > 1,
                canGoNext: provider.currentPage < provider.totalPages,
                onPrevious: () => provider.goToPage(provider.currentPage - 1),
                onNext: () => provider.goToPage(provider.currentPage + 1),
                onFirst: () => provider.goToPage(1),
                onLast: () => provider.goToPage(provider.totalPages),
                jumpToPage: provider.goToPage,
                isLoading: provider.listStatus == DataUiStatus.loading,
                jumpController: _jumpController,
              ),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: provider.load,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                title: 'Item History',
                subtitle: widget.itemName,
                actions: [
                  IconButton(
                    tooltip: 'History Filters',
                    onPressed: _openFilters,
                    icon: Badge(
                      isLabelVisible: provider.activeFilterCount > 0,
                      label: Text('${provider.activeFilterCount}'),
                      child: const Icon(Icons.filter_alt_rounded),
                    ),
                  ),
                  PopupMenuButton<bool>(
                    tooltip: 'Export History',
                    enabled: !provider.isExporting,
                    icon: provider.isExporting
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_download_outlined),
                    onSelected: (excel) => provider.export(excel: excel),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: false, child: Text('Export PDF')),
                      PopupMenuItem(value: true, child: Text('Export Excel')),
                    ],
                  ),
                ],
              ),
              SliverToBoxAdapter(child: _summary(provider)),
              ..._rows(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary(RequisitionItemHistoryProvider provider) {
    if (provider.summaryStatus == DataUiStatus.error) {
      return RequisitionMessage(
        icon: Icons.error_outline_rounded,
        text: provider.summaryError ?? 'Failed to load totals',
        onRetry: provider.fetchSummary,
      );
    }
    final summary = provider.summary;
    if (summary == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }

    final theme = Theme.of(context);
    String quantity(double value) =>
        '${requisitionQuantity(value)} ${summary.unitSymbol}'.trim();
    Widget total(String label, String value) => Expanded(
      child: Column(
        spacing: 2,
        children: [
          Text(label, style: theme.cardDetail, textAlign: TextAlign.center),
          Text(value, style: theme.cardTitle, textAlign: TextAlign.center),
        ],
      ),
    );
    List<Widget> breakdown(
      String title,
      List<RequisitionHistoryBreakdown> rows,
    ) => [
      if (rows.isNotEmpty) ...[
        const Divider(height: 12),
        Text(title, style: theme.cardTitle),
        for (final row in rows)
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  '${row.label} (${row.count})',
                  style: theme.cardDetail,
                ),
              ),
              Text(quantity(row.quantity), style: theme.cardDetail),
              Text(requisitionMoney(row.amount), style: theme.cardValue),
            ],
          ),
      ],
    ];

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 8,
              children: [
                total('Total Quantity', quantity(summary.totalQuantity)),
                total('Total Amount', requisitionMoney(summary.totalAmount)),
                total('Requisitions', '${summary.requisitionCount}'),
              ],
            ),
            ...breakdown('By Status', summary.byStatus),
            ...breakdown('By Project Work', summary.byProjectWork),
          ],
        ),
      ),
    );
  }

  List<Widget> _rows(RequisitionItemHistoryProvider provider) {
    return switch (provider.listStatus) {
      DataUiStatus.initial || DataUiStatus.loading => const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 90),
        ),
      ],
      DataUiStatus.error => [
        requisitionMessageSliver(
          RequisitionMessage(
            icon: Icons.error_outline_rounded,
            text: provider.listError ?? 'Failed to load the history',
            onRetry: provider.fetchRows,
          ),
        ),
      ],
      DataUiStatus.empty => [
        requisitionMessageSliver(
          RequisitionMessage(
            icon: Icons.manage_search_rounded,
            text: provider.activeFilterCount > 0
                ? 'No requisitions match these filters.'
                : 'This item has not been requisitioned before.',
          ),
        ),
      ],
      _ => [
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 12),
          sliver: SliverList.builder(
            itemCount: provider.rows.length,
            itemBuilder: (context, index) => _row(provider.rows[index]),
          ),
        ),
      ],
    };
  }

  Widget _row(RequisitionItemHistoryRow row) {
    final theme = Theme.of(context);
    return Card(
      key: ValueKey(row.lineId),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
          AppRoutes.requisitionDetails,
          arguments: row.requisitionId,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(row.requisitionNo, style: theme.cardTitle),
                  ),
                  RequisitionStatusChip(
                    status: row.status,
                    label: row.statusDisplay,
                  ),
                ],
              ),
              if (row.projectWorkName != null)
                RequisitionCardRow(
                  icon: Icons.engineering_outlined,
                  text: row.projectWorkName!,
                ),
              if (row.boqTitle != null || row.budgetTitle != null)
                RequisitionCardRow(
                  icon: Icons.list_alt_rounded,
                  text: [?row.boqTitle, ?row.budgetTitle].join(' · '),
                ),
              RequisitionCardRow(
                icon: Icons.event_rounded,
                text: requisitionDate(row.createdAt),
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      '${requisitionQuantity(row.quantity)} ${row.unitSymbol} × '
                      '${requisitionMoney(row.unitPrice)}',
                      style: theme.cardDetail,
                    ),
                  ),
                  Text(requisitionMoney(row.lineTotal), style: theme.cardTitle),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
