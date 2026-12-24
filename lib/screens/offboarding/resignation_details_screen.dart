import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/resignation_models.dart';
import '../../models/permission_models.dart';
import '../../providers/offboardingProviders/resignation_details_provider_base.dart';
import '../../repositories/offboardingRepositories/offboarding_repository_base.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/exit_date_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/layout/master_detail_layout.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/resignation_form_modal.dart';
import 'utils/offboarding_widgets.dart';

/// Details page for one resignation request, shared by My Resignation Requests and
/// Employee Resignation Management.
///
/// Update, cancel and submit are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories icon appears in
/// the app bar once the request has been submitted and the backend returns
/// approval layers; HR may approve / reject / override per approver when the
/// backend says the signed-in employee can, and the requester's own page only
/// follows the chain.
///
/// Each feature supplies its own [provider], [refreshList] (the list provider's
/// `refreshAfterChange`, which has to be handed in because the two providers share
/// no state) and [policySource] (the edit form's notice policies), and may add
/// [extraFabActions] (audit history). The host rebuilds this when its provider
/// notifies (it watches the provider).
class ResignationDetailsScreen extends StatefulWidget {
  final ResignationDetailsProviderBase provider;
  final int resignationId;
  final Future<void> Function() refreshList;
  final OffboardingNoticePolicySource policySource;

  /// HR's page: whose resignation it is, a notice length HR may agree and an
  /// approver's decisions on the signatory chain.
  final bool forHr;
  final List<ActionButton> extraFabActions;

  const ResignationDetailsScreen({
    super.key,
    required this.provider,
    required this.resignationId,
    required this.refreshList,
    required this.policySource,
    this.forHr = false,
    this.extraFabActions = const [],
  });

  @override
  State<ResignationDetailsScreen> createState() =>
      _ResignationDetailsScreenState();
}

class _ResignationDetailsScreenState extends State<ResignationDetailsScreen> {
  ResignationDetailsProviderBase get _provider => widget.provider;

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
    await _provider.fetchDetails(widget.resignationId, force: true);
  }

  void _goBack() => closeDetails(context);

  /// Beside a list the pane's own close button leads the app bar.
  bool get _inPane => DetailsPaneScope.maybeOf(context) != null;

  Future<void> _openEditModal(ResignationDetailModel details) async {
    final reasons = await _provider.loadReasons();
    if (reasons == null || !mounted) return;
    final result = await showAppSheet<ResignationFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ResignationFormModal(
        policySource: widget.policySource,
        reasons: reasons,
        companyId: details.companyId,
        forHr: widget.forHr,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await _provider.updateResignation(
      widget.resignationId,
      result,
    );
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmSubmit() async {
    final confirmed = await confirmOffboardingAction(
      context,
      icon: Icons.send_rounded,
      color: AppStatusColors.hue(AccentHue.teal),
      title: 'Submit Resignation Request',
      message:
          'Submit this resignation request for approval? You will not be able to edit it afterwards.',
      confirmLabel: 'Submit',
    );
    if (!confirmed || !mounted) return;
    final success = await _provider.submitResignation(widget.resignationId);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmCancel(ResignationDetailModel details) async {
    final confirmed = await confirmOffboardingAction(
      context,
      icon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      title: 'Cancel Resignation Request',
      message: 'Are you sure you want to cancel this resignation request?',
      confirmLabel: 'Cancel Request',
      content: Text(
        details.reasonLabel,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
    if (!confirmed || !mounted) return;
    final success = await _provider.cancelResignation(widget.resignationId);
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
                ? 'Resignation Details'
                : 'Resignation #${details.id}',
            subtitle: details == null
                ? null
                : '${widget.forHr ? '${details.employee.displayName}\n' : ''}'
                      'Submitted: ${formatOffboardingDate(details.submissionDate)}',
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
                                title: 'Resignation Signatories',
                                history: details?.signatoryHistory,
                                // A decision can approve or reject the request,
                                // which the list shows. Refetches the details
                                // only: re-running the permission check would
                                // flip the page to its spinner.
                                refreshData: () async {
                                  await provider.fetchDetails(
                                    widget.resignationId,
                                    force: true,
                                    quiet: true,
                                  );
                                  if (mounted) await widget.refreshList();
                                },
                              )
                            : SignatoryDetailsSection.viewOnly(
                                title: 'Resignation Signatories',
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
            resignationId: widget.resignationId,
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
  final ResignationDetailsProviderBase provider;
  final int resignationId;
  final bool forHr;
  final Future<void> Function(ResignationDetailModel details) onEdit;
  final Future<void> Function() onSubmit;
  final Future<void> Function(ResignationDetailModel details) onCancel;
  final List<ActionButton> extraFabActions;

  const _DetailsBody({
    required this.provider,
    required this.resignationId,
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
        onRefresh: () => provider.fetchDetails(resignationId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              OffboardingMessageSliver(
                message:
                    provider.detailsError ??
                    'Failed to load resignation details',
              )
            else if (details == null)
              const OffboardingMessageSliver(message: 'No details available')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                sliver: SliverList.list(
                  children: [
                    _resignationCard(context, details),
                    const SizedBox(height: 12),
                    if (forHr) ...[
                      offboardingEmployeeCard(details.employee),
                      const SizedBox(height: 12),
                    ],
                    offboardingTextCard(
                      context,
                      icon: Icons.notes_rounded,
                      color: AppStatusColors.hue(AccentHue.teal),
                      title: 'Reason Details',
                      text: details.reasonDetails,
                      emptyText: 'No detailed reason statement provided.',
                    ),
                    const SizedBox(height: 12),
                    offboardingTextCard(
                      context,
                      icon: Icons.chat_bubble_outline_rounded,
                      color: AppStatusColors.hue(AccentHue.indigo),
                      title: 'Employee Comments',
                      text: details.employeeComments,
                      emptyText: 'No remarks provided.',
                    ),
                    const SizedBox(height: 12),
                    _letterCard(context, details),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _resignationCard(
    BuildContext context,
    ResignationDetailModel details,
  ) {
    final color = context.statusColors.readableGraphic(
      offboardingStatusColor(details.status),
    );
    final textTheme = Theme.of(context).textTheme;
    final agreedDays = details.actualNoticePeriodDays;
    return InfoCardDetailed(
      icon: Icons.person_remove_alt_1_outlined,
      color: color,
      title: 'Resignation',
      subtitle: details.reasonLabel.isEmpty ? null : details.reasonLabel,
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.statusDisplay.isNotEmpty
                ? details.statusDisplay
                : offboardingStatusLabel(details.status),
            color: color,
            fontSize: textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.help_outline_rounded,
          label: 'Resignation Reason',
          value: offboardingOrDash(details.reasonLabel),
        ),
        InfoRow(
          icon: Icons.policy_outlined,
          label: 'Notice Period Policy',
          value: offboardingOrDash(details.noticePeriodTypeDisplay),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Submission Date',
          value: formatOffboardingDate(details.submissionDate),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Notice Start Date',
          value: formatOffboardingDate(details.noticePeriodStartDate),
        ),
        InfoRow(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Standard Notice Period',
          value: formatOffboardingDays(details.standardNoticePeriodDays),
        ),
        InfoRow(
          icon: Icons.timelapse_rounded,
          label: 'Actual Notice Period',
          value: agreedDays == null
              ? '—'
              : agreedDays == 0
              ? '0 Days (leaves immediately)'
              : formatOffboardingDays(agreedDays),
        ),
        InfoRow(
          icon: Icons.event_busy_outlined,
          label: 'Last Working Day',
          value: details.lastWorkingDay == null
              ? 'To be determined'
              : formatOffboardingDate(details.lastWorkingDay),
        ),
        // The employee becomes Resigned the day after the last working day.
        InfoRow(
          icon: Icons.event_repeat_outlined,
          label: 'Becomes Resigned On',
          value: details.lastWorkingDay == null
              ? 'To be determined'
              : formatOffboardingDate(
                  exitDateForLastWorkingDay(details.lastWorkingDay!),
                ),
        ),
        if (details.paymentInLieuAmount != null)
          InfoRow(
            icon: Icons.payments_outlined,
            label: 'Payment In Lieu',
            value: formatOffboardingAmount(details.paymentInLieuAmount!),
          ),
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Filed By',
          value: details.createdByHr ? 'HR' : 'Employee',
        ),
      ],
    );
  }

  Widget _letterCard(BuildContext context, ResignationDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    final url = details.letterUrl;
    return InfoCardDetailed(
      icon: Icons.attach_file_rounded,
      color: context.statusColors.readableGraphic(
        AppStatusColors.hue(AccentHue.deepOrange),
      ),
      title: 'Resignation Letter',
      rows: [
        if (url == null)
          SizedBox(
            width: double.infinity,
            child: Text(
              'No document attached.',
              style: textTheme.labelLarge?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          )
        else
          OffboardingRemoteDocumentTile(
            url: url,
            fileName: details.letterFileName ?? 'Resignation letter',
          ),
      ],
    );
  }

  Widget? _buildFab(BuildContext context, ResignationDetailModel? details) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      ...extraFabActions,
      if (provider.hasCancelPermission && details.canCancel)
        ActionButton(
          onPressed: () => onCancel(details),
          icon: Icons.cancel_outlined,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Request',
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
          tooltip: 'Edit Request',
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
