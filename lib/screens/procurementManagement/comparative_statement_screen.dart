import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/comparative_statement_models.dart';
import '../../providers/procurementManagementProviders/comparative_statement_list_provider.dart';
import '../../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_date_field.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/comparative_statement_modals.dart';
import 'utils/comparative_statement_widgets.dart';

/// Opens a statement's own page. [companyId] is whose RFQ it is on.
Future<Object?> openComparativeStatement(
  String id, {
  String? companyId,
}) async => AppRoutes.navigatorKey.currentState?.pushNamed(
  AppRoutes.comparativeStatementDetails,
  arguments: (id: id, companyId: companyId),
);

/// The quotations of each RFQ side by side, and who each item goes to.
class ComparativeStatementScreen extends StatelessWidget {
  const ComparativeStatementScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ComparativeStatementListProvider(
      context.read<ComparativeStatementRepository>(),
    ),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final ComparativeStatementListProvider _provider = context
      .read<ComparativeStatementListProvider>();

  late final _rfqSearch = DebouncedSearchController(
    (q) => _provider.options.rfqs.search(q),
  );

  @override
  void dispose() {
    _rfqSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openComparativeStatement(id, companyId: _provider.companyId);
    // It may have been awarded, submitted or decided there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final created = await showCreateComparison(
      context,
      companyId: _provider.companyId!,
    );
    if (created == null || !mounted) return;
    await _provider.fetch(silent: true);
    if (created.id.isNotEmpty && mounted) await _open(created.id);
  }

  void _history(ComparisonRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.comparisonHistoryById(row.id),
    title: 'Comparative Statement History',
    name: row.comparisonNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<ComparisonRow, ComparativeStatementListProvider>(
        route: AppRoutes.comparativeStatements,
        title: 'Comparative Statements',
        searchHint: 'Search by comparison number, RFQ number or status...',
        emptyIcon: Icons.compare_arrows_rounded,
        emptyText: 'No comparative statements yet.',
        filteredEmptyText: 'No comparative statements match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.comparativeStatement,
          PermissionAction.view,
        ),
        pickers: {'rfq': _rfqSearch},
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.comparisonHistory,
                model: 'SupplierQuotationComparison',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Comparative Statement',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(
    ComparativeStatementListProvider provider,
    double width,
  ) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.statuses,
      value: provider.filter(ComparativeStatementListProvider.statusFilter),
      onChanged: (v) =>
          provider.setFilter(ComparativeStatementListProvider.statusFilter, v),
    ),
    ErpPickerField(
      picker: provider.options.rfqs,
      search: _rfqSearch,
      label: 'RFQ',
      hint: 'All RFQs',
      icon: Icons.request_quote_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(ComparativeStatementListProvider.rfqFilter),
      onChanged: (id) =>
          provider.setFilter(ComparativeStatementListProvider.rfqFilter, id),
    ),
    ErpDateField(
      label: 'Created From',
      isDense: true,
      value: provider.filter(ComparativeStatementListProvider.fromFilter),
      onChanged: (v) =>
          provider.setFilter(ComparativeStatementListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'Created Until',
      isDense: true,
      value: provider.filter(ComparativeStatementListProvider.toFilter),
      onChanged: (v) =>
          provider.setFilter(ComparativeStatementListProvider.toFilter, v),
    ),
  ];

  Widget _card(ComparativeStatementListProvider provider, ComparisonRow row) =>
      ErpCard(
        tag: row.comparisonNo,
        title: row.rfqNo.isEmpty ? '—' : row.rfqNo,
        subtitle: 'Request for quotation',
        onTap: () => _open(row.id),
        status: row.status.isEmpty
            ? null
            : (
                label: row.statusLabel.isEmpty ? row.status : row.statusLabel,
                color: comparisonStatusColor(row.status),
              ),
        details: [
          CardDetail('Quotations', '${row.quotationCount}'),
          CardDetail('Awarded Items', '${row.awardedCount}'),
          CardDetail('Unawarded Items', '${row.unawardedCount}'),
          if (row.createdByName.isNotEmpty)
            CardDetail('Created By', row.createdByName),
        ],
        footer: row.createdAt == null
            ? null
            : 'Created ${erpDateTime(row.createdAt)}',
        actions: [
          if (provider.canViewHistory)
            (
              icon: Icons.history_rounded,
              label: 'View History',
              onTap: () => _history(row),
            ),
        ],
      );
}
