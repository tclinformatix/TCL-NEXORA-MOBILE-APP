import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_assignment_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_assignment_details_provider.dart';
import '../../repositories/assetManagementRepositories/asset_assignment_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/expandable_fab.dart';
import 'asset_screen.dart';
import 'modals/asset_assignment_modals.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import 'utils/asset_status_colors.dart';

/// One assignment: the asset, who has it, and for how long.
class AssetAssignmentDetailsScreen extends StatelessWidget {
  final String id;

  const AssetAssignmentDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetAssignmentDetailsProvider(
      repository: context.read<AssetAssignmentRepository>(),
      id: id,
    ),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final AssetAssignmentDetailsProvider _provider = context
      .read<AssetAssignmentDetailsProvider>();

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

  Future<void> _edit(AssetAssignmentRecord record) async {
    final company = await _provider.findCompany();
    if (company == null || !mounted) return;
    await showErpSheet<void>(
      context,
      AssetAssignmentFormModal(
        repository: _provider.repository,
        companyId: company,
        record: record,
        onSave: _provider.update,
      ),
    );
  }

  Future<void> _remove(AssetAssignmentRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Remove Assignment',
      subtitle:
          'Take ${record.assetName} back from '
          '${record.operatorName ?? 'its operator'}?',
      confirmLabel: 'Remove',
      icon: Icons.link_off_rounded,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.remove();
  }

  void _history(AssetAssignmentRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetAssignmentHistoryById(record.id),
    title: 'Assignment History',
    name: record.assetName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetAssignmentDetailsProvider>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: 'Asset Assignment',
      title: record?.assetName,
      subtitle: record?.assetCode,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.assetAssignment,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      fab: record == null ? null : _fab(provider, record),
      cards: record == null ? const [] : _cards(provider, record),
    );
  }

  Widget? _fab(
    AssetAssignmentDetailsProvider provider,
    AssetAssignmentRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Edit Assignment',
        onPressed: () => _edit(record),
      ),
    if (provider.canRemove)
      ActionButton(
        icon: Icons.link_off_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Remove Assignment',
        onPressed: () => _remove(record),
      ),
  ]);

  List<Widget> _cards(
    AssetAssignmentDetailsProvider provider,
    AssetAssignmentRecord record,
  ) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.assignment_ind_outlined,
      color: AppTheme.secondaryColor,
      title: 'Assignment Overview',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            record.status,
            assetAllocationColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Assigned From',
          value: erpDate(record.assignedFrom),
        ),
        InfoRow(
          icon: Icons.event_busy_outlined,
          label: 'Assigned Until',
          value: erpDate(record.assignedTo),
        ),
        InfoRow(
          icon: Icons.place_outlined,
          label: 'Location',
          value: erpOrDash(record.locationName),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Project',
          value: erpOrDash(record.projectName),
        ),
        InfoRow(
          icon: Icons.verified_outlined,
          label: 'Condition',
          value: erpOrDash(record.condition),
        ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.inventory_2_outlined,
      color: Colors.indigo,
      title: 'Asset',
      rows: [
        InfoRow(
          icon: Icons.inventory_2_outlined,
          label: 'Name',
          value: erpOrDash(record.assetName),
        ),
        InfoRow(
          icon: Icons.qr_code_rounded,
          label: 'Code',
          value: erpOrDash(record.assetCode),
        ),
        if (provider.canViewAsset)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => openAsset(record.assetId),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open Asset'),
            ),
          ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.person_outline_rounded,
      color: Colors.teal,
      title: 'Operator',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Name',
          value: erpOrDash(record.operatorName),
        ),
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: erpOrDash(record.operatorId),
        ),
      ],
    ),
    // Only an assignment made for a request has one.
    if (record.requesterName != null)
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.assignment_outlined,
        color: Colors.orange,
        title: 'Asset Request',
        rows: [
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Requested By',
            value: record.requesterName,
          ),
          InfoRow(
            icon: Icons.badge_outlined,
            label: 'Employee ID',
            value: erpOrDash(record.requesterId),
          ),
          InfoRow(
            icon: Icons.sell_outlined,
            label: 'Request Type',
            value: erpOrDash(record.requestType),
          ),
        ],
      ),
    ErpTextCard(title: 'Notes', icon: Icons.notes_rounded, text: record.notes),
  ];
}
