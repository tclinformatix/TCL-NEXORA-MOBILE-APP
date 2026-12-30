import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/inventoryManagement/uom_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/uom_list_provider.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/uom_bulk_repository.dart';
import '../../repositories/inventoryManagementRepositories/uom_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_list_tools.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/uom_modals.dart';

/// Opens a unit's own page.
Future<Object?> openUom(String id) async => AppRoutes.navigatorKey.currentState
    ?.pushNamed(AppRoutes.unitOfMeasurementDetails, arguments: id);

/// A company's units of measurement.
class UomScreen extends StatelessWidget {
  const UomScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => UomListProvider(
      context.read<UomRepository>(),
      reports: context.read<ReportFileRepository>(),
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
  late final UomListProvider _provider = context.read<UomListProvider>();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openUom(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    UomRow? created;
    await showErpSheet<void>(
      context,
      UomFormModal(
        onSave: (draft) async {
          created = await _provider.create(draft);
          return created != null;
        },
      ),
    );
    // As on the web, the new unit opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _open(id);
  }

  Future<void> _delete(UomRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete UOM',
      subtitle: 'Are you sure you want to delete "${row.name}"?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(UomRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.uomHistoryById(row.id),
    title: 'UOM History',
    name: row.name,
  );

  List<Widget> _appBarActions(UomListProvider provider) {
    final company = provider.company;
    if (!provider.canView || company == null) return const [];
    return [
      if (provider.canExport)
        ErpExportMenu(
          exporting: provider.isExporting,
          onExport: provider.export,
        ),
      ErpBulkMenu(
        repository: context.read<UomBulkRepository>(),
        companyId: company.id,
        companyName: company.companyName,
        formats: provider.bulkFormats,
        noun: 'UOM',
        intro: 'Create units of measurement for ',
        rowNoun: 'unit',
        onCompleted: () {
          if (mounted) provider.fetch(silent: true);
        },
      ),
    ];
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<UomRow, UomListProvider>(
        route: AppRoutes.unitOfMeasurement,
        title: 'Unit of Measurement',
        searchHint: 'Search by name or symbol...',
        emptyIcon: Icons.straighten_rounded,
        emptyText: 'No Unit of Measurement Records Found.',
        filteredEmptyText: 'No units match this search.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.unitOfMeasurement,
          PermissionAction.view,
        ),
        pickers: const {},
        filters: (provider, width) => const [],
        appBarActions: _appBarActions,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.uomHistory,
                model: 'Unit of Measure',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create UOM',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  Widget _card(UomListProvider provider, UomRow row) => ErpCard(
    tag: row.symbol,
    title: row.name,
    onTap: () => _open(row.id),
    actions: [
      if (provider.canViewHistory)
        (
          icon: Icons.history_rounded,
          label: 'View History',
          onTap: () => _history(row),
        ),
      if (provider.canDelete)
        (
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          onTap: () => _delete(row),
        ),
    ],
  );
}
