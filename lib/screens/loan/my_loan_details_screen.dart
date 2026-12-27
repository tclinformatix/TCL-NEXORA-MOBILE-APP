import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/loan/loan_details_models.dart';
import '../../models/permission_models.dart';
import '../../providers/loanProviders/my_loan_details_provider.dart';
import '../../repositories/loanRepositories/my_loan_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/my_loan_form_modal.dart';
import 'utils/loan_details_cards.dart';
import 'utils/loan_details_tabs.dart';
import 'utils/loan_settlement_widgets.dart';
import 'utils/loan_utils.dart';
import 'utils/my_loan_widgets.dart';

/// Details page for one of the signed-in employee's own loans.
///
/// Two tabs — the details and the repayment schedule — plus the settlements of
/// a loan that has been paid out (where the borrower can pay it off early), an
/// interest breakdown when the loan has an amortization schedule, and, once the loan has
/// approval layers, a view-only Signatories action: the requester can see who
/// still has to sign it, which is the question that sends people to this page.
/// Edit, submit and delete are only offered for a Draft, each gated on the
/// employee's permission *and* the loan's own `can_*` flag; the application PDF
/// needs only `view`.
///
/// The repayment schedule comes from the portfolio, not the management
/// `employee-statistics` endpoint (which the employee has no access to), so it
/// loads independently of the loan and a failure there costs only that tab.
///
/// Like the management details page it owns a route-scoped provider, so a
/// bottom sheet opened from it can't `context.read` that provider.
class MyLoanDetailsScreen extends StatelessWidget {
  final MyLoanDetailsArgs args;

  const MyLoanDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          MyLoanDetailsProvider(repository: context.read<MyLoanRepository>()),
      child: _MyLoanDetailsView(loanId: args.loanId, companyId: args.companyId),
    );
  }
}

class _MyLoanDetailsView extends StatefulWidget {
  final int loanId;
  final int? companyId;

  const _MyLoanDetailsView({required this.loanId, required this.companyId});

  @override
  State<_MyLoanDetailsView> createState() => _MyLoanDetailsViewState();
}

class _MyLoanDetailsViewState extends State<_MyLoanDetailsView> {
  int get _id => widget.loanId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyLoanDetailsProvider>();
      provider.resetState();
      provider.setCompanyId(widget.companyId);
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<MyLoanDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    // Not awaited: the template list only decides whether a picker is shown.
    unawaited(provider.fetchApplicationTemplates(_id));
    await provider.loadAll(_id);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEditModal(LoanDetailModel details) async {
    final provider = context.read<MyLoanDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Could not work out your company. Pull down to refresh and try again.',
        type: ToastType.warning,
      );
      return;
    }
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          MyLoanFormModal(companyId: companyId, initialDetails: details),
    );
    if (payload == null || !mounted) return;
    await provider.updateLoan(_id, payload);
  }

  Future<void> _confirmSubmit(LoanDetailModel details) async {
    final confirmed = await confirmSubmitMyLoan(
      context,
      amount: details.loanAmount,
    );
    if (!confirmed || !mounted) return;
    await context.read<MyLoanDetailsProvider>().submit(_id);
  }

  Future<void> _confirmDelete(LoanDetailModel details) async {
    final confirmed = await confirmDeleteMyLoan(
      context,
      amount: details.loanAmount,
    );
    if (!confirmed || !mounted) return;
    // Read up front: leaving the page disposes this State.
    final provider = context.read<MyLoanDetailsProvider>();
    if (await provider.deleteLoan(_id) && mounted) _goBack();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyLoanDetailsProvider>();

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
                PermissionFeature.myLoans,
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
    final hasAmortization = provider.amortization?.hasSchedule == true;
    final hasSettlements =
        details != null && loanTakesSettlements(details.status);

    return DefaultTabController(
      length: 2 + (hasSettlements ? 1 : 0) + (hasAmortization ? 1 : 0),
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: details == null
                  ? 'My Loan'
                  : (details.loanTypeName.isEmpty
                        ? 'Loan #${details.id}'
                        : details.loanTypeName),
              subtitle: details == null
                  ? null
                  : loanStatusLabel(details.status),
              actions: buildDetailsAppBarActions(
                signatories: hasSignatories && signatories != null
                    ? DetailsBarAction(
                        label: 'Signatories',
                        icon: Icons.groups_rounded,
                        onPressed: () => _openSignatories(
                          signatories,
                          details?.signatoryHistory,
                        ),
                      )
                    : null,
                actions: [if (details != null) _pdfAction(provider)],
              ),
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
                      title: 'Repayment',
                      icon: Icons.event_repeat_rounded,
                    ),
                    if (hasSettlements)
                      const TabHeader(
                        title: 'Settlements',
                        icon: Icons.price_check_rounded,
                      ),
                    if (hasAmortization)
                      const TabHeader(
                        title: 'Interest Breakdown',
                        icon: Icons.stacked_bar_chart_rounded,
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
                loanId: _id,
                onEdit: _openEditModal,
                onSubmit: _confirmSubmit,
                onDelete: _confirmDelete,
              ),
              _buildRepaymentTab(provider),
              if (hasSettlements)
                MyLoanSettlementsTab(
                  loanId: _id,
                  canSettle:
                      provider.hasCreatePermission &&
                      details.status.toUpperCase() != 'COMPLETED',
                  onChanged: () => provider.loadAll(_id),
                ),
              if (hasAmortization)
                LoanAmortizationTab(
                  status: provider.amortizationStatus,
                  amortization: provider.amortization,
                  onRefresh: () => provider.fetchAmortization(_id, force: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRepaymentTab(MyLoanDetailsProvider provider) {
    final entry = provider.portfolioEntry(_id);
    return LoanRepaymentScheduleTab(
      status: provider.portfolioStatus,
      error: provider.portfolioError,
      loan: entry?.toScheduleStats(),
      onRefresh: () => provider.fetchPortfolio(force: true),
      emptyScheduleMessage:
          'No repayment schedule yet — it appears once your loan has been approved and paid out.',
    );
  }

  /// The loan application. The company may have more than one template active
  /// and not enforce its default, in which case the employee picks.
  DetailsBarAction _pdfAction(MyLoanDetailsProvider provider) {
    final templates = provider.applicationTemplates;
    final loading = provider.downloadStatus == DataUiStatus.loading;
    if (templates?.canChoose != true) {
      return DetailsBarAction(
        label: 'Download Application',
        icon: Icons.picture_as_pdf_rounded,
        loading: loading,
        onPressed: () => provider.downloadApplication(_id),
      );
    }

    return DetailsBarAction(
      label: 'Download Application',
      icon: Icons.picture_as_pdf_rounded,
      loading: loading,
      menu: [
        for (final template in templates!.templates)
          DetailsBarMenuEntry(
            label: 'Application — ${template.name}',
            icon: template.isDefault
                ? Icons.star_rounded
                : Icons.description_outlined,
            onSelected: () =>
                provider.downloadApplication(_id, templateId: template.id),
          ),
      ],
    );
  }

  /// The requester follows the chain; deciding on it is the approvers' page
  /// (Loan Management).
  void _openSignatories(
    HrmSignatoryDetails signatories,
    SignatoryHistory? history,
  ) {
    showSignatoryModal(
      context,
      SignatoryDetailsSection.viewOnly(
        title: 'Loan Signatories',
        signatories: signatories.layers,
        reportedStatus: signatories.overallStatus,
        history: history,
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _goBack,
      ),
    );
  }
}

// ── Details tab ──────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final MyLoanDetailsProvider provider;
  final int loanId;
  final Future<void> Function(LoanDetailModel details) onEdit;
  final Future<void> Function(LoanDetailModel details) onSubmit;
  final Future<void> Function(LoanDetailModel details) onDelete;

  const _DetailsTab({
    required this.provider,
    required this.loanId,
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
        onRefresh: () => provider.fetchDetails(loanId, force: true),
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
                      provider.detailsError ?? 'Failed to load your loan',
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
                  child: LoanDetailsCards(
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

  Widget? _buildFab(LoanDetailModel? details) {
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
    return ExpandableFab(children: actions);
  }
}
