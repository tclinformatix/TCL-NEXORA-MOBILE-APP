import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../providers/salaryAdvanceProviders/my_advance_details_provider.dart';
import '../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/my_advance_form_modal.dart';
import 'utils/my_advance_widgets.dart';
import 'utils/salary_advance_details_cards.dart';
import 'utils/salary_advance_details_tabs.dart';
import 'utils/salary_advance_utils.dart';

/// Details page for one of the signed-in employee's own advances.
///
/// Two tabs plus, once the advance has approval layers, a view-only Signatories
/// tab — the requester can see who still has to sign it, which is the question
/// that sends people to this page. Edit, submit and delete are only offered for
/// a Draft, each gated on the employee's permission *and* the advance's own
/// `can_*` flag; the application PDF needs only `view`.
///
/// The recovery schedule comes from the portfolio, not the management
/// `employee-statistics` endpoint (which the employee has no access to), so it
/// loads independently of the advance and a failure there costs only that tab.
///
/// Like the management details page it owns a route-scoped provider, so a
/// bottom sheet opened from it can't `context.read` that provider.
class MyAdvanceDetailsScreen extends StatelessWidget {
  final MyAdvanceDetailsArgs args;

  const MyAdvanceDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MyAdvanceDetailsProvider(
        repository: context.read<MyAdvanceRepository>(),
      ),
      child: _MyAdvanceDetailsView(
        advanceId: args.advanceId,
        companyId: args.companyId,
      ),
    );
  }
}

class _MyAdvanceDetailsView extends StatefulWidget {
  final int advanceId;
  final int? companyId;

  const _MyAdvanceDetailsView({
    required this.advanceId,
    required this.companyId,
  });

  @override
  State<_MyAdvanceDetailsView> createState() => _MyAdvanceDetailsViewState();
}

class _MyAdvanceDetailsViewState extends State<_MyAdvanceDetailsView> {
  int get _id => widget.advanceId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyAdvanceDetailsProvider>();
      provider.resetState();
      provider.setCompanyId(widget.companyId);
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<MyAdvanceDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    // Not awaited: the template list only decides whether a picker is shown.
    provider.fetchApplicationTemplates(_id);
    await provider.loadAll(_id);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEditModal(SalaryAdvanceDetailModel details) async {
    final provider = context.read<MyAdvanceDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      // Not known until the portfolio has loaded (or the page was opened with one).
      CustomToast.showToast(
        'Could not work out your company. Pull down to refresh and try again.',
        type: ToastType.warning,
      );
      return;
    }
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          MyAdvanceFormModal(companyId: companyId, initialDetails: details),
    );
    if (payload == null || !mounted) return;
    await provider.updateAdvance(_id, payload);
  }

  Future<void> _confirmSubmit(SalaryAdvanceDetailModel details) async {
    final confirmed = await confirmSubmitMyAdvance(
      context,
      amount: details.advanceAmount,
    );
    if (!confirmed || !mounted) return;
    await context.read<MyAdvanceDetailsProvider>().submit(_id);
  }

  Future<void> _confirmDelete(SalaryAdvanceDetailModel details) async {
    final confirmed = await confirmDeleteMyAdvance(
      context,
      amount: details.advanceAmount,
    );
    if (!confirmed || !mounted) return;
    // Read up front: leaving the page disposes this State.
    final provider = context.read<MyAdvanceDetailsProvider>();
    if (await provider.deleteAdvance(_id) && mounted) _goBack();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyAdvanceDetailsProvider>();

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
                PermissionFeature.myAdvances,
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

    return DefaultTabController(
      length: hasSignatories ? 3 : 2,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: details == null
                  ? 'My Advance'
                  : 'Salary Advance #${details.id}',
              subtitle: details == null
                  ? null
                  : salaryAdvanceStatusLabel(details.status),
              actions: [if (details != null) _buildPdfMenu(provider)],
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const TabHeader(
                      title: 'Details',
                      icon: Icons.info_outline_rounded,
                    ),
                    const TabHeader(
                      title: 'Recovery',
                      icon: Icons.event_repeat_rounded,
                    ),
                    if (hasSignatories)
                      const TabHeader(
                        title: 'Signatories',
                        icon: Icons.groups_rounded,
                      ),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _DetailsTab(
                provider: provider,
                advanceId: _id,
                onEdit: _openEditModal,
                onSubmit: _confirmSubmit,
                onDelete: _confirmDelete,
              ),
              _buildRecoveryTab(provider),
              if (hasSignatories && details != null && signatories != null)
                SignatoryDetailsSection(
                  taskType: SignatoryTaskType.salaryAdvance,
                  taskObjectId: signatories.taskObjectId.isEmpty
                      ? details.id.toString()
                      : signatories.taskObjectId,
                  title: 'Salary Advance Signatories',
                  auditHistoryTitle: 'Signatory Audit History',
                  signatories: signatories.layers,
                  // The requester only watches the chain.
                  hasApprovePermission: false,
                  hasRejectPermission: false,
                  hasOverridePermission: false,
                  hasAuditViewPermission: false,
                  backend: BackendSource.hrm,
                  // Refetches the details only: re-running the permission check
                  // would flip the page to its spinner and reset the tab.
                  refreshData: () => provider.fetchDetails(_id, force: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecoveryTab(MyAdvanceDetailsProvider provider) {
    final entry = provider.portfolioEntry(_id);
    return SalaryAdvanceScheduleTab(
      status: provider.portfolioStatus,
      error: provider.portfolioError,
      advance: entry?.toScheduleStats(),
      onRefresh: () => provider.fetchPortfolio(force: true),
      emptyScheduleMessage:
          'No recovery schedule yet — it appears once your advance has been approved and paid out.',
    );
  }

  /// The advance application. The company may have more than one template
  /// active and not enforce its default, in which case the employee picks.
  Widget _buildPdfMenu(MyAdvanceDetailsProvider provider) {
    if (provider.downloadStatus == DataUiStatus.loading) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final templates = provider.applicationTemplates;
    if (templates?.canChoose != true) {
      return IconButton(
        tooltip: 'Download Application',
        icon: const Icon(Icons.picture_as_pdf_rounded),
        onPressed: () => provider.downloadApplication(_id),
      );
    }

    return PopupMenuButton<int>(
      tooltip: 'Download Application',
      icon: const Icon(Icons.picture_as_pdf_rounded),
      onSelected: (templateId) =>
          provider.downloadApplication(_id, templateId: templateId),
      itemBuilder: (context) => [
        for (final template in templates!.templates)
          PopupMenuItem<int>(
            value: template.id,
            child: Row(
              spacing: 8,
              children: [
                Icon(
                  template.isDefault
                      ? Icons.star_rounded
                      : Icons.description_outlined,
                  size: 18,
                  color: template.isDefault ? Colors.amber : null,
                ),
                Flexible(child: Text('Application — ${template.name}')),
              ],
            ),
          ),
      ],
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _goBack,
      ),
    );
  }
}

// ── Details tab ──────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final MyAdvanceDetailsProvider provider;
  final int advanceId;
  final Future<void> Function(SalaryAdvanceDetailModel details) onEdit;
  final Future<void> Function(SalaryAdvanceDetailModel details) onSubmit;
  final Future<void> Function(SalaryAdvanceDetailModel details) onDelete;

  const _DetailsTab({
    required this.provider,
    required this.advanceId,
    required this.onEdit,
    required this.onSubmit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final details = provider.details;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(details),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(advanceId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.detailsError ??
                          'Failed to load your salary advance',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else if (details == null)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No details available')),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                sliver: SliverToBoxAdapter(
                  // Who it is for is the page title; the audit trail is the
                  // management side's.
                  child: SalaryAdvanceDetailsCards(
                    details: details,
                    showEmployee: false,
                    showAudit: false,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(SalaryAdvanceDetailModel? details) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasDeletePermission && details.canDelete)
        ActionButton(
          onPressed: () => onDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Request',
        ),
      if (provider.hasSubmitPermission && details.canSubmit)
        ActionButton(
          onPressed: () => onSubmit(details),
          icon: Icons.send_rounded,
          color: Colors.teal,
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
    return ExpandableFab(distance: 112, children: actions);
  }
}
