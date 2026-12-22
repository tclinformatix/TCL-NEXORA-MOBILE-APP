import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/leaveManagement/signatory_layer_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/leaveManagementProviders/signatory_layer_details_provider.dart';
import '../../providers/leaveManagementProviders/signatory_layers_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/signatory_layer_form_modals.dart';
import 'utils/signatory_layer_utils.dart';

class SignatoryLayerDetailsScreen extends StatefulWidget {
  final int signatoryLayerId;

  const SignatoryLayerDetailsScreen({
    super.key,
    required this.signatoryLayerId,
  });

  @override
  State<SignatoryLayerDetailsScreen> createState() =>
      _SignatoryLayerDetailsScreenState();
}

class _SignatoryLayerDetailsScreenState
    extends State<SignatoryLayerDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<SignatoryLayerDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.signatoryLayerId);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<SignatoryLayersProvider>().fetchStep(silent: true);
  }

  Future<void> _openEdit(SignatoryLayerDetailModel details) async {
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SignatoryLayerEditModal(
        seed: SignatoryLayerEditSeed.fromDetail(details),
      ),
    );
    if (result == null || !mounted) return;
    final success = await context
        .read<SignatoryLayerDetailsProvider>()
        .updateLayer(widget.signatoryLayerId, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(SignatoryLayerDetailModel details) async {
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Signatory Layer',
        subtitle:
            'Delete Layer ${details.layer} (${details.leavePolicy.leaveType})?',
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final success = await context
              .read<SignatoryLayerDetailsProvider>()
              .deleteLayer(widget.signatoryLayerId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(SignatoryLayerDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SignatoryLayerDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.signatoryLayerId, force: true),
          title: 'Signatory Layer History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.title ??
                'Layer ${details.layer} (${details.leavePolicy.leaveType})',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryLayerDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _loadingShell();
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(leading: _backButton()),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.signatoryLayers,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      floatingActionButton: _buildFab(provider, details),
      body: RefreshIndicator(
        onRefresh: () =>
            provider.fetchDetails(widget.signatoryLayerId, force: true),
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: _backButton(),
              title: 'Signatory Layer Details',
              subtitle: details == null
                  ? null
                  : 'Layer ${details.layer} • ${details.leavePolicy.leaveType}',
            ),
            ..._body(provider, details),
          ],
        ),
      ),
    );
  }

  Widget _loadingShell() {
    return Scaffold(
      appBar: AppBar(leading: _backButton()),
      body: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _backButton() {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }

  List<Widget> _body(
    SignatoryLayerDetailsProvider provider,
    SignatoryLayerDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 5, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) return [_message('No signatory layer details found')];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _overviewCard(details),
            const SizedBox(height: 12),
            _signatoriesSection(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _overviewCard(SignatoryLayerDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.layers_outlined,
      color: AppTheme.primaryColor,
      title: 'Layer ${details.layer}',
      subtitle: details.leavePolicy.leaveType,
      rows: [
        InfoRow(
          icon: Icons.event_note_outlined,
          label: 'Leave Policy',
          value: details.leavePolicy.leaveType,
        ),
        InfoRow(
          icon: Icons.format_list_numbered_rounded,
          label: 'Layer Level',
          valueWidget: SignatoryLayerBadge(layer: details.layer),
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Location',
          value: details.location.name,
        ),
        InfoRow(
          icon: Icons.account_tree_outlined,
          label: 'Department',
          value: departmentLabel(details.department),
        ),
      ],
    );
  }

  Widget _signatoriesSection(SignatoryLayerDetailModel details) {
    final theme = Theme.of(context);
    final count = details.signatories.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            spacing: 8,
            children: [
              const Icon(Icons.groups_outlined, size: 20),
              Expanded(
                child: Text(
                  'Signatories',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              GenericChip(
                label: '$count Assigned',
                color: AppTheme.primaryColor,
              ),
            ],
          ),
        ),
        if (details.signatories.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(
                'No signatories assigned',
                style: theme.textTheme.labelLarge,
              ),
            ),
          )
        else
          for (var i = 0; i < details.signatories.length; i++)
            SignatoryLayerSignatoryTile(
              index: i + 1,
              signatory: details.signatories[i],
            ),
      ],
    );
  }

  Widget _auditCard(SignatoryLayerDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.history_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created At',
          value: formatLayerDate(details.createdAt, withTime: true),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Updated At',
          value: formatLayerDate(details.updatedAt, withTime: true),
        ),
      ],
    );
  }

  Widget? _buildFab(
    SignatoryLayerDetailsProvider provider,
    SignatoryLayerDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Signatory Layer',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Signatory Layer',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        backgroundColor: actions.first.color,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  Widget _message(String text) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
