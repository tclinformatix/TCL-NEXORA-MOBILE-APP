import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_request_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_request_details_provider.dart';
import '../../repositories/assetManagementRepositories/asset_request_repository.dart';
import '../../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'asset_return_screens.dart';
import 'asset_screen.dart';
import 'modals/asset_request_modals.dart';
import 'modals/asset_return_modals.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import 'utils/asset_status_colors.dart';

/// One asset request: what was asked for, why, and the asset it was given.
class AssetRequestDetailsScreen extends StatelessWidget {
  final AssetRequestScope scope;
  final String id;

  const AssetRequestDetailsScreen({
    super.key,
    required this.scope,
    required this.id,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetRequestDetailsProvider(
      repository: context.read<AssetRequestRepository>(),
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
  late final AssetRequestDetailsProvider _provider = context
      .read<AssetRequestDetailsProvider>();

  AssetRequestScope get _scope => _provider.scope;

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

  void _openSignatories(AssetRequestRecord record) => showSignatoryModal(
    context,
    // The requester follows the chain; deciding happens on the other page.
    _scope.isMine
        ? SignatoryDetailsSection.viewOnly(
            title: 'Asset Request Signatories',
            signatories: record.signatories,
            history: record.signatoryHistory,
          )
        : SignatoryDetailsSection.erp(
            taskType: SignatoryTaskType.assetrequest,
            taskObjectId: record.id,
            title: 'Asset Request Signatories',
            signatories: record.signatories,
            history: record.signatoryHistory,
            refreshData: _provider.load,
          ),
  );

  void _edit(AssetRequestRecord record) => showErpSheet<void>(
    context,
    AssetRequestFormModal(
      repository: _provider.repository,
      companyId: record.companyId,
      record: record,
      onSave: _provider.update,
    ),
  );

  void _assign(AssetRequestRecord record) => showErpSheet<void>(
    context,
    AssetAssignModal(
      repository: _provider.repository,
      record: record,
      onSave: _provider.assign,
    ),
  );

  Future<void> _submit({required bool again}) async {
    final confirmed = await confirmErpAction(
      context,
      title: again ? 'Resubmit Request' : 'Submit Request',
      subtitle: again
          ? 'Send this request round for approval again?'
          : 'Send this request for approval? It cannot be edited while it '
                'is being approved.',
      confirmLabel: again ? 'Resubmit' : 'Submit',
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
    );
    if (!confirmed || !mounted) return;
    await (again ? _provider.resubmit() : _provider.submit());
  }

  Future<void> _removeAssignment(AssetRequestRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Remove Assignment',
      subtitle:
          'Take ${record.assignment.assetName ?? 'the asset'} back from '
          '${record.requesterName}?',
      confirmLabel: 'Remove',
      icon: Icons.link_off_rounded,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.removeAssignment();
  }

  Future<void> _returnAsset(AssetRequestRecord record) async {
    final assignment = record.assignment;
    final id = await showAssetReturnCreate(
      context,
      companyId: record.companyId,
      target: (
        assignmentId: assignment.assignmentId!,
        label: assignment.assetName ?? 'The assigned asset',
      ),
    );
    if (id == null || id.isEmpty || !mounted) return;
    await openAssetReturn(AssetReturnScope.mine, id);
    if (mounted) await _provider.load();
  }

  Future<void> _delete(AssetRequestRecord record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Asset Request',
      subtitle: 'Delete the request for ${record.subCategoryName}?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete() && mounted) _back();
  }

  void _history(AssetRequestRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetRequestHistoryById(_scope.baseUrl, record.id),
    title: 'Asset Request History',
    name: record.subCategoryName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetRequestDetailsProvider>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: 'Asset Request',
      title: record?.subCategoryName,
      subtitle: record == null
          ? null
          : _scope.isMine
          ? record.categoryName
          : 'By ${record.requesterName} (${record.requesterId})',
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

  Widget? _fab(
    AssetRequestDetailsProvider provider,
    AssetRequestRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canAssign)
      ActionButton(
        icon: Icons.assignment_ind_outlined,
        color: Colors.teal,
        tooltip: 'Assign Asset',
        onPressed: () => _assign(record),
      ),
    if (provider.canRemoveAssignment)
      ActionButton(
        icon: Icons.link_off_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Remove Assignment',
        onPressed: () => _removeAssignment(record),
      ),
    if (provider.canReturnAsset)
      ActionButton(
        icon: Icons.assignment_return_outlined,
        color: Colors.teal,
        tooltip: 'Return Asset',
        onPressed: () => _returnAsset(record),
      ),
    if (provider.canSubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Submit Request',
        onPressed: () => _submit(again: false),
      ),
    if (provider.canResubmit)
      ActionButton(
        icon: Icons.replay_rounded,
        color: Colors.teal,
        tooltip: 'Resubmit Request',
        onPressed: () => _submit(again: true),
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

  List<Widget> _cards(AssetRequestRecord record) {
    final assignment = record.assignment;
    final assetId = assignment.assetId;
    final canOpenAsset =
        !_scope.isMine &&
        _provider.can(PermissionFeature.asset, PermissionAction.view);
    final months = record.durationMonths;

    return [
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.assignment_outlined,
        color: AppTheme.secondaryColor,
        title: 'Request Overview',
        rows: [
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            valueWidget: erpChipValue(
              record.statusLabel,
              assetRequestStatusColor(record.status),
            ),
          ),
          InfoRow(
            icon: Icons.sell_outlined,
            label: 'Request Type',
            value: erpOrDash(record.requestTypeLabel),
          ),
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Requester',
            value: erpOrDash(record.requesterName),
          ),
          InfoRow(
            icon: Icons.business_rounded,
            label: 'Company',
            value: erpOrDash(record.companyName),
          ),
          InfoRow(
            icon: Icons.schedule_rounded,
            label: 'Requested On',
            value: erpDate(record.createdAt),
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.inventory_2_outlined,
        color: Colors.indigo,
        title: 'What Is Needed',
        rows: [
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Category',
            value: erpOrDash(record.categoryName),
          ),
          InfoRow(
            icon: Icons.account_tree_outlined,
            label: 'Sub Category',
            value: erpOrDash(record.subCategoryName),
          ),
          InfoRow(
            icon: Icons.numbers_rounded,
            label: 'Quantity',
            value: '${record.quantity}',
          ),
          InfoRow(
            icon: Icons.event_outlined,
            label: 'Required By',
            value: erpDate(record.requiredDate),
          ),
          InfoRow(
            icon: Icons.timelapse_rounded,
            label: 'Duration',
            value: record.isTemporary && months != null
                ? erpCount(months, 'month')
                : erpOrDash(record.durationTypeLabel),
          ),
          if (record.isForProject)
            InfoRow(
              icon: Icons.work_outline_rounded,
              label: 'Project',
              value: erpOrDash(record.projectName),
            ),
        ],
      ),
      // Nothing is allocated before the request is approved.
      if (record.isApproved || assignment.assignmentId != null)
        InfoCardDetailed(
          margin: erpCardMargin,
          icon: Icons.assignment_ind_outlined,
          color: Colors.teal,
          title: 'Assigned Asset',
          rows: [
            InfoRow(
              icon: Icons.flag_outlined,
              label: 'Allocation',
              valueWidget: erpChipValue(
                assignment.status,
                assetAllocationColor(assignment.status),
              ),
            ),
            if (assignment.assetName != null) ...[
              InfoRow(
                icon: Icons.inventory_2_outlined,
                label: 'Asset',
                value: assignment.assetName,
              ),
              InfoRow(
                icon: Icons.category_outlined,
                label: 'Asset Category',
                value: erpOrDash(assignment.assetCategory),
              ),
              InfoRow(
                icon: Icons.account_tree_outlined,
                label: 'Asset Sub Category',
                value: erpOrDash(assignment.assetSubCategory),
              ),
              if (canOpenAsset && assetId != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => openAsset(assetId),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Open Asset'),
                  ),
                ),
            ],
          ],
        ),
      ErpTextCard(
        title: 'Description',
        icon: Icons.notes_rounded,
        text: record.description,
      ),
      ErpTextCard(
        title: 'Justification',
        icon: Icons.help_outline_rounded,
        text: record.justification,
      ),
    ];
  }
}
