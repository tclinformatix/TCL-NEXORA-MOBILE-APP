import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/working_location_transfer_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/working_location_transfer_details_providers.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/layout/master_detail_layout.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/working_location_transfer_form_modal.dart';
import 'utils/employee_widgets.dart';
import 'utils/working_location_transfer_widgets.dart';

/// What Employee Working Location Transfer Management's details route is given:
/// the transfer and the company the list is showing. The details response carries
/// no company, and the edit form needs one to list the locations that may be
/// chosen.
class WorkingLocationTransferDetailsArgs {
  final int transferId;
  final int? companyId;

  const WorkingLocationTransferDetailsArgs({
    required this.transferId,
    this.companyId,
  });
}

/// Details page for one working location transfer, shared by My Working Location
/// Transfer Requests and Employee Working Location Transfer Management.
///
/// Update, cancel and submit are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories icon appears in
/// the app bar once the transfer has been submitted and the backend returns
/// approval layers; HR may approve / reject / override per approver when the
/// backend says the signed-in employee can, and the requester's own page only
/// follows the chain.
///
/// Each feature supplies its own [provider], [refreshList] (the list provider's
/// `refreshAfterChange`, which has to be handed in because the two providers share
/// no state) and [locationSource] (the edit form's destination list), and may add
/// [extraFabActions] (audit history). The host rebuilds this when its provider
/// notifies (it watches the provider).
class WorkingLocationTransferDetailsScreen extends StatefulWidget {
  final WorkingLocationTransferDetailsProviderBase provider;
  final int transferId;

  /// The company whose locations the edit form lists; null falls back to the
  /// user's first company.
  final int? companyId;
  final Future<void> Function() refreshList;
  final WorkingLocationTransferLocationSource locationSource;

  /// HR's page: whose transfer it is, a past effective date and an approver's
  /// decisions on the signatory chain.
  final bool forHr;
  final List<ActionButton> extraFabActions;

  const WorkingLocationTransferDetailsScreen({
    super.key,
    required this.provider,
    required this.transferId,
    required this.refreshList,
    required this.locationSource,
    this.companyId,
    this.forHr = false,
    this.extraFabActions = const [],
  });

  @override
  State<WorkingLocationTransferDetailsScreen> createState() =>
      _WorkingLocationTransferDetailsScreenState();
}

class _WorkingLocationTransferDetailsScreenState
    extends State<WorkingLocationTransferDetailsScreen> {
  WorkingLocationTransferDetailsProviderBase get _provider => widget.provider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !_provider.hasViewPermission) return;
    await _provider.fetchDetails(widget.transferId, force: true);
  }

  void _goBack() => closeDetails(context);

  /// Beside a list the pane's own close button leads the app bar.
  bool get _inPane => DetailsPaneScope.maybeOf(context) != null;

  Future<void> _openEditModal(WorkingLocationTransferDetail details) async {
    final companyId =
        widget.companyId ?? await _provider.loadFallbackCompanyId();
    if (companyId == null || !mounted) return;
    final result = await showAppSheet<WorkingLocationTransferFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => WorkingLocationTransferFormModal(
        locationSource: widget.locationSource,
        companyId: companyId,
        forHr: widget.forHr,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await _provider.updateTransfer(widget.transferId, result);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmSubmit() async {
    final confirmed = await confirmEmployeeAction(
      context,
      icon: Icons.send_rounded,
      confirmIcon: Icons.send_rounded,
      color: AppStatusColors.hue(AccentHue.teal),
      title: 'Submit Working Location Transfer',
      message:
          'Submit this transfer for approval? You will not be able to edit it afterwards.',
      confirmLabel: 'Submit',
      isIrreversible: true,
    );
    if (!confirmed || !mounted) return;
    final success = await _provider.submitTransfer(widget.transferId);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmCancel() async {
    final confirmed = await confirmEmployeeAction(
      context,
      icon: Icons.cancel_outlined,
      confirmIcon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      title: 'Cancel Working Location Transfer',
      message:
          'Are you sure you want to cancel this working location transfer?',
      confirmLabel: 'Cancel Transfer',
      isIrreversible: true,
    );
    if (!confirmed || !mounted) return;
    final success = await _provider.cancelTransfer(widget.transferId);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: _backBar(),
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: _backBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                provider.permissionFeature,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    final signatories = details?.signatoryDetails;
    final hasSignatories = signatories?.layers.isNotEmpty == true;

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: _inPane
                ? null
                : IconButton(
                    tooltip: 'Back',
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
            title: details == null
                ? 'Transfer Details'
                : 'Transfer #${details.id}',
            subtitle: details == null
                ? null
                : '${widget.forHr ? '${details.employee.displayName}\n' : ''}'
                      'Effective: ${formatEmployeeDate(details.transferDate)}',
            actions: buildDetailsAppBarActions(
              signatories: hasSignatories && signatories != null
                  ? DetailsBarAction(
                      label: 'Signatories',
                      icon: Icons.groups_rounded,
                      onPressed: () => showSignatoryModal(
                        context,
                        widget.forHr
                            ? SignatoryDetailsSection.hrm(
                                details: signatories,
                                title: 'Transfer Signatories',
                                history: details?.signatoryHistory,
                                // A decision can approve or reject the transfer,
                                // which the list shows. Refetches the details
                                // only: re-running the permission check would
                                // flip the page to its spinner.
                                refreshData: () async {
                                  await provider.fetchDetails(
                                    widget.transferId,
                                    force: true,
                                    quiet: true,
                                  );
                                  if (mounted) await widget.refreshList();
                                },
                              )
                            : SignatoryDetailsSection.viewOnly(
                                title: 'Transfer Signatories',
                                signatories: signatories.layers,
                                reportedStatus: signatories.overallStatus,
                                history: details?.signatoryHistory,
                              ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
        body: SafeArea(
          top: false,
          child: _DetailsBody(
            provider: provider,
            transferId: widget.transferId,
            forHr: widget.forHr,
            onEdit: _openEditModal,
            onSubmit: _confirmSubmit,
            onCancel: _confirmCancel,
            extraFabActions: widget.extraFabActions,
          ),
        ),
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: _inPane
          ? CloseButton(onPressed: _goBack)
          : IconButton(
              tooltip: 'Back',
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  final WorkingLocationTransferDetailsProviderBase provider;
  final int transferId;
  final bool forHr;
  final Future<void> Function(WorkingLocationTransferDetail details) onEdit;
  final Future<void> Function() onSubmit;
  final Future<void> Function() onCancel;
  final List<ActionButton> extraFabActions;

  const _DetailsBody({
    required this.provider,
    required this.transferId,
    required this.forHr,
    required this.onEdit,
    required this.onSubmit,
    required this.onCancel,
    required this.extraFabActions,
  });

  @override
  Widget build(BuildContext context) {
    final details = provider.details;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, details),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(transferId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              EmployeeMessageSliver(
                message:
                    provider.detailsError ??
                    'Failed to load working location transfer details',
                onRetry: () => provider.fetchDetails(transferId, force: true),
              )
            else if (details == null)
              const EmployeeMessageSliver(message: 'No details available')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                sliver: SliverList.list(
                  children: [
                    _transferCard(context, details),
                    const SizedBox(height: 12),
                    if (forHr) ...[
                      transferEmployeeCard(details.employee),
                      const SizedBox(height: 12),
                    ],
                    transferReasonCard(context, details.reason),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _transferCard(
    BuildContext context,
    WorkingLocationTransferDetail details,
  ) {
    final color = context.statusColors.readableGraphic(
      transferStatusColor(details.status),
    );
    return InfoCardDetailed(
      icon: Icons.swap_horiz_rounded,
      color: color,
      title: 'Transfer',
      subtitle: transferRouteLabel(
        details.currentLocation,
        details.transferredLocation,
      ),
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: TransferStatusChip(
            status: details.status,
            display: details.statusDisplay,
          ),
        ),
        InfoRow(
          icon: Icons.task_alt_rounded,
          label: 'Transfer Applied',
          value: details.transferApplied ? 'Yes' : 'No',
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Effective Date',
          value: formatEmployeeDate(details.transferDate),
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Current Location',
          value: employeeOrDash(details.currentLocation?.label),
        ),
        InfoRow(
          icon: Icons.pin_drop_outlined,
          label: 'Destination Location',
          value: employeeOrDash(details.transferredLocation?.label),
        ),
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Initiated By',
          value: details.initiatedBy.fullName.isEmpty
              ? '—'
              : '${details.initiatedBy.displayName}'
                    '${details.filedByHr ? ' • HR' : ''}',
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Requested At',
          value: formatTransferDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatTransferDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    BuildContext context,
    WorkingLocationTransferDetail? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      ...extraFabActions,
      if (provider.hasCancelPermission && details.canCancel)
        ActionButton(
          onPressed: onCancel,
          icon: Icons.cancel_outlined,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Transfer',
        ),
      if (provider.hasSubmitPermission && details.canSubmit)
        ActionButton(
          onPressed: onSubmit,
          icon: Icons.send_rounded,
          color: context.statusColors.solidBackground(
            AppStatusColors.hue(AccentHue.teal),
          ),
          tooltip: 'Submit for Approval',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Transfer',
        ),
    ];

    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: actions.first.color,
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }
}
