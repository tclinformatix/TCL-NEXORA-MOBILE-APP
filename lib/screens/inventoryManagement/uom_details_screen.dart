import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/inventoryManagement/uom_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/uom_details_provider.dart';
import '../../repositories/inventoryManagementRepositories/uom_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/uom_modals.dart';

/// One unit of measurement and how many conversion rules use it.
class UomDetailsScreen extends StatelessWidget {
  final String id;

  const UomDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        UomDetailsProvider(repository: context.read<UomRepository>(), id: id),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final UomDetailsProvider _provider = context.read<UomDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(UomRecord record) => showErpSheet<void>(
    context,
    UomFormModal(record: record, onSave: _provider.update),
  );

  Future<void> _delete(UomRecord record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete UOM',
      subtitle: 'Are you sure you want to delete "${record.name}"?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  void _history(UomRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.uomHistoryById(record.id),
    title: 'UOM History',
    name: record.name,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UomDetailsProvider>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: 'Unit of Measurement',
      title: record?.name,
      subtitle: record?.companyName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.unitOfMeasurement,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      fab: record == null ? null : _fab(provider, record),
      cards: record == null ? const [] : _cards(record),
    );
  }

  Widget? _fab(UomDetailsProvider provider, UomRecord record) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_outlined,
        color: AppTheme.primaryColor,
        tooltip: 'Edit UOM',
        onPressed: () => _edit(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_outline_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete UOM',
        onPressed: () => _delete(record),
      ),
  ]);

  List<Widget> _cards(UomRecord record) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.straighten_rounded,
      color: AppTheme.secondaryColor,
      title: 'UOM Specifications',
      rows: [
        InfoRow(
          icon: Icons.title_rounded,
          label: 'UOM Name',
          value: erpOrDash(record.name),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Symbol',
          value: erpOrDash(record.symbol),
        ),
        InfoRow(
          icon: Icons.business_outlined,
          label: 'Company',
          value: erpOrDash(record.companyName),
        ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.swap_horiz_rounded,
      color: Colors.teal,
      title: 'Conversion Rules',
      rows: [
        InfoRow(
          icon: Icons.north_east_rounded,
          label: 'Conversions From This Unit',
          value: '${record.conversionsFrom}',
        ),
        InfoRow(
          icon: Icons.south_west_rounded,
          label: 'Conversions To This Unit',
          value: '${record.conversionsTo}',
        ),
      ],
    ),
  ];
}
