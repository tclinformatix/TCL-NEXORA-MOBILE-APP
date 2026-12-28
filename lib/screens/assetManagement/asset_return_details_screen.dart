import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_return_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_return_details_provider.dart';
import '../../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/asset_return_modals.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import 'utils/asset_status_colors.dart';

/// One return request: the asset, why it is coming back, and the approval.
class AssetReturnDetailsScreen extends StatelessWidget {
  final AssetReturnScope scope;
  final String id;

  const AssetReturnDetailsScreen({
    super.key,
    required this.scope,
    required this.id,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetReturnDetailsProvider(
      repository: context.read<AssetReturnRepository>(),
      scope: scope,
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
  late final AssetReturnDetailsProvider _provider = context
      .read<AssetReturnDetailsProvider>();

  AssetReturnScope get _scope => _provider.scope;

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

  void _openSignatories(AssetReturnRecord record) => showSignatoryModal(
    context,
    // The requester follows the chain; deciding happens on the other page.
    _scope.isMine
        ? SignatoryDetailsSection.viewOnly(
            title: 'Return Request Signatories',
            signatories: record.signatories,
            history: record.signatoryHistory,
          )
        : SignatoryDetailsSection.erp(
            taskType: SignatoryTaskType.assetreturnrequest,
            taskObjectId: record.id,
            title: 'Return Request Signatories',
            signatories: record.signatories,
            history: record.signatoryHistory,
            refreshData: _provider.load,
          ),
  );

  void _edit(AssetReturnRecord record) => showErpSheet<void>(
    context,
    AssetReturnFormModal(
      repository: _provider.repository,
      // An edit has nothing to pick from a company.
      companyId: '',
      record: record,
      onSave: _provider.update,
    ),
  );

  Future<void> _delete(AssetReturnRecord record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Return Request',
      subtitle: 'Delete the request to return ${record.assetName}?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete() && mounted) _back();
  }

  void _history(AssetReturnRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetReturnHistoryById(_scope.baseUrl, record.id),
    title: 'Return Request History',
    name: record.assetName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetReturnDetailsProvider>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: 'Return Request',
      title: record?.assetName,
      subtitle: record?.assetCode,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        _scope.feature,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      appBarActions: record == null || record.signatories.isEmpty
          ? const []
          : buildDetailsAppBarActions(
              signatories: DetailsBarAction(
                label: 'Signatories',
                icon: Icons.groups_rounded,
                onPressed: () => _openSignatories(record),
              ),
            ),
      fab: record == null ? null : _fab(provider, record),
      cards: record == null ? const [] : _cards(record),
    );
  }

  Widget? _fab(AssetReturnDetailsProvider provider, AssetReturnRecord record) =>
      erpFab([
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
            tooltip: 'Edit Request',
            onPressed: () => _edit(record),
          ),
        if (provider.canDelete)
          ActionButton(
            icon: Icons.delete_rounded,
            color: AppTheme.dangerColor,
            tooltip: 'Delete Request',
            onPressed: () => _delete(record),
          ),
      ]);

  List<Widget> _cards(AssetReturnRecord record) {
    final assignment = record.assignment;
    return [
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.assignment_return_outlined,
        color: AppTheme.secondaryColor,
        title: 'Return Overview',
        rows: [
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            valueWidget: erpChipValue(
              record.status,
              assetReturnStatusColor(record.statusKey),
            ),
          ),
          InfoRow(
            icon: Icons.schedule_rounded,
            label: 'Requested On',
            value: erpDate(record.createdAt),
          ),
          if (!_scope.isMine)
            InfoRow(
              icon: Icons.person_outline_rounded,
              label: 'Returned By',
              value: erpOrDash(assignment.operatorName),
            ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.inventory_2_outlined,
        color: Colors.indigo,
        title: 'Assigned Asset',
        rows: [
          InfoRow(
            icon: Icons.inventory_2_outlined,
            label: 'Asset',
            value: erpOrDash(record.assetName),
          ),
          InfoRow(
            icon: Icons.qr_code_rounded,
            label: 'Code',
            value: erpOrDash(record.assetCode),
          ),
          InfoRow(
            icon: Icons.event_available_outlined,
            label: 'Assigned From',
            value: erpDate(assignment.assignedFrom),
          ),
          InfoRow(
            icon: Icons.place_outlined,
            label: 'Location',
            value: erpOrDash(assignment.locationName),
          ),
          InfoRow(
            icon: Icons.work_outline_rounded,
            label: 'Project',
            value: erpOrDash(assignment.projectName),
          ),
        ],
      ),
      ErpTextCard(
        title: 'Reason',
        icon: Icons.help_outline_rounded,
        text: record.reason,
      ),
      ErpTextCard(
        title: 'Condition',
        icon: Icons.verified_outlined,
        text: record.condition,
      ),
    ];
  }
}
