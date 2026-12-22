import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../providers/payrollProviders/payroll_run_provider.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/payroll_cost_center_modal.dart';
import 'modals/payroll_run_bank_advice_modal.dart';
import 'modals/payroll_run_calculate_modal.dart';
import 'modals/payroll_run_export_modal.dart';
import 'modals/payroll_run_modals.dart';
import 'payroll_run_detail_tabs.dart';
import 'payroll_run_overview_tab.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// One payroll run: **Overview** (the warnings, lifecycle, pay flow,
/// disbursement and paperwork tiles the web shows above its tabs, then the
/// run profile and where the money went), **Accounting** (ledger vouchers and
/// the document trail), **Bank Advices** and **Employees & Exceptions**.
///
/// The workflow lives in the app bar — Signatories, Payroll Record, Calculate
/// / Recalculate, Finalize, Disburse, Export PDF / Excel — and Edit, Delete
/// and Audit History on the Overview tab's FAB. Paying happens on the Payroll
/// Disbursement page, which Disburse opens on this run. Payroll Record opens
/// the run's Records page.
///
/// The screen creates its own [PayrollRunDetailsProvider], so each pushed page
/// has its own state.
class PayrollRunDetailsScreen extends StatelessWidget {
  final int runId;

  const PayrollRunDetailsScreen({super.key, required this.runId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PayrollRunDetailsProvider(
        repository: context.read<PayrollRunRepository>(),
        runId: runId,
      ),
      child: const _PayrollRunDetailsView(),
    );
  }
}

class _PayrollRunDetailsView extends StatefulWidget {
  const _PayrollRunDetailsView();

  @override
  State<_PayrollRunDetailsView> createState() => _PayrollRunDetailsViewState();
}

class _PayrollRunDetailsViewState extends State<_PayrollRunDetailsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  PayrollRunDetailsProvider get _provider =>
      context.read<PayrollRunDetailsProvider>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = _provider;
      await provider.checkPermissions(context: context, forceRefresh: true);
      if (!mounted || !provider.hasViewPermission) return;
      await provider.load();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  /// A failed refresh keeps the page that is already on screen and says so.
  Future<void> _refresh() async {
    final provider = _provider;
    await provider.refresh();
    if (!mounted) return;
    final error = provider.detailsError;
    if (error != null) CustomToast.showToast(error, type: ToastType.error);
  }

  /// The list shows the run's status and totals, and shares no state with
  /// this page.
  Future<void> _refreshList() async {
    if (!mounted) return;
    await context.read<PayrollRunProvider>().refresh();
  }

  Future<T?> _sheet<T>(Widget child) {
    return showAppSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => child,
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(PayrollRunDetail run) async {
    final result = await _sheet<({String runName, String notes})>(
      PayrollRunEditModal(run: run),
    );
    if (result == null || !mounted) return;
    final ok = await _provider.updateRun(
      runName: result.runName,
      notes: result.notes,
    );
    if (ok) await _refreshList();
  }

  void _confirmDelete(PayrollRunDetail run) {
    final provider = _provider;
    var busy = false;
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Payroll Run',
        subtitle: 'Are you sure you want to delete this payroll run?',
        content: Text(
          '${run.runName} (${run.payPeriodName})',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          final ok = await provider.deleteRun();
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
          if (ok) {
            await _refreshList();
            _back();
          }
        },
      ),
    );
  }

  void _openHistory(PayrollRunDetail run) {
    final provider = _provider;
    _sheet<void>(
      ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: provider.fetchHistory,
          title: 'Payroll Run History',
          moduleHeaderWidget: Text(
            'Payroll Run #${run.id}',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  Future<void> _calculate(PayrollRunDetail run, {required bool again}) async {
    final options = await _sheet<PayrollRunCalculationOptions>(
      PayrollRunCalculateModal(run: run, isRecalculate: again),
    );
    if (options == null || !mounted) return;
    final ok = await _provider.calculate(options, isRecalculate: again);
    if (ok) await _refreshList();
  }

  void _confirmFinalize() {
    final provider = _provider;
    showAppDialog(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.check_circle_outline_rounded,
        primaryColor: Colors.green,
        title: 'Finalize',
        subtitle:
            'Are you sure you want to finalize this payroll run? This action '
            'cannot be undone.',
        isIrreversible: true,
        confirmLabel: 'Finalize',
        confirmIcon: Icons.check_circle_outline_rounded,
        onConfirm: () async {
          Navigator.pop(dialogContext);
          final ok = await provider.finalize();
          if (ok) await _refreshList();
        },
      ),
    );
  }

  /// Paying moved to its own page — which lists only who is still owed, can
  /// pay part of a salary, and shows holds — so this opens that page on this
  /// run rather than duplicating it.
  Future<void> _openDisbursement() async {
    final provider = _provider;
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payrollDisbursementDetails,
      arguments: provider.runId,
    );
    if (!mounted) return;
    await provider.refresh();
    await _refreshList();
  }

  /// The run's records: the Summary of Salary and the editable sheet. Edits
  /// there change the run's totals and what its warnings say, so the page
  /// reloads on the way back.
  Future<void> _openRecords() async {
    final provider = _provider;
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payrollRunRecords,
      arguments: provider.runId,
    );
    if (!mounted) return;
    await provider.refresh();
    await _refreshList();
  }

  void _disburse() {
    final provider = _provider;
    if (provider.cannotDisburse) {
      // A disabled button with no explanation is the thing to avoid, so the
      // reason travels with it.
      CustomToast.showToast(
        'Payroll cannot be disbursed for this company. '
        '${provider.disbursementBlockers.join(' ')}',
        type: ToastType.warning,
      );
      return;
    }
    _openDisbursement();
  }

  void _export(TaxExportFormat format) {
    _sheet<void>(PayrollRunExportModal(provider: _provider, format: format));
  }

  Future<void> _generateAdvice(PayrollRunDetail run) async {
    final raised = await _sheet<BankAdviceGenerated>(
      PayrollRunBankAdviceModal(runId: run.id, companyId: run.companyId),
    );
    if (raised != null && mounted) await _provider.fetchAdvices();
  }

  void _assignCostCenters(PayrollRunDetail run) {
    final provider = _provider;
    final companyId = run.companyId;
    if (companyId == null) return;
    showPayrollCostCenterSheet(
      context,
      companyId: companyId,
      extraEmployees: provider.unassignedEmployees,
      onChanged: provider.fetchCoverage,
    );
  }

  void _openSignatories(HrmSignatoryDetails signatories) {
    final provider = _provider;
    showSignatoryModal(
      context,
      SignatoryDetailsSection.hrm(
        details: signatories,
        title: 'Payroll Run Signatories',
        history: provider.details?.signatoryHistory,
        // A decision can approve the run, which changes everything on the
        // page and the list. Refetches the data only: re-running the
        // permission check would flip the page to its spinner.
        refreshData: () async {
          await provider.refresh();
          await _refreshList();
        },
      ),
    );
  }

  List<Widget> _appBarActions(
    PayrollRunDetailsProvider provider,
    PayrollRunDetail run,
  ) {
    final can = provider.permissions;
    final locked = provider.actionsLocked;
    final signatories = run.signatoryDetails;

    return buildDetailsAppBarActions(
      // Which actions apply changes with the run's state, so they all live in
      // the menu and the bar does not reshuffle as the run moves along.
      overflowThreshold: 0,
      signatories: signatories != null && signatories.layers.isNotEmpty
          ? DetailsBarAction(
              label: 'Signatories',
              icon: Icons.groups_rounded,
              onPressed: () => _openSignatories(signatories),
            )
          : null,
      actions: [
        if (run.canViewPayrollRecords)
          DetailsBarAction(
            label: 'Payroll Record',
            icon: Icons.table_rows_outlined,
            onPressed: locked ? null : _openRecords,
          ),
        if (run.canCalculate && can.calculate)
          DetailsBarAction(
            label: 'Calculate',
            icon: Icons.play_arrow_rounded,
            onPressed: locked ? null : () => _calculate(run, again: false),
          ),
        if (run.canRecalculate && can.calculate)
          DetailsBarAction(
            label: 'Recalculate',
            icon: Icons.refresh_rounded,
            onPressed: locked ? null : () => _calculate(run, again: true),
          ),
        if (run.canFinalize && can.finalize)
          DetailsBarAction(
            label: 'Finalize',
            icon: Icons.check_circle_outline_rounded,
            color: Colors.green,
            loading: provider.isBusy,
            onPressed: locked ? null : _confirmFinalize,
          ),
        if (run.canMarkAsPaid && can.canPay)
          DetailsBarAction(
            label: 'Disburse',
            icon: Icons.payments_outlined,
            onPressed: locked ? null : _disburse,
          ),
        if (can.export && run.canViewPayrollRecords)
          DetailsBarAction(
            label: 'Export PDF',
            icon: Icons.picture_as_pdf_outlined,
            onPressed: () => _export(TaxExportFormat.pdf),
          ),
        if (can.excelExport && run.canViewPayrollRecords)
          DetailsBarAction(
            label: 'Export Excel',
            icon: Icons.table_view_outlined,
            onPressed: () => _export(TaxExportFormat.excel),
          ),
      ],
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget _plainScaffold(Widget body) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: _back,
        ),
      ),
      body: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _plainScaffold(const Center(child: CircularProgressIndicator()));
    }

    if (!provider.hasViewPermission) {
      return _plainScaffold(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.payrollRunManagement,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final run = provider.details;
    if (run == null) {
      if (provider.detailsStatus == DataUiStatus.error) {
        return _plainScaffold(
          CustomScrollView(
            slivers: [
              PayrollListMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load the payroll run',
                message:
                    provider.detailsError ?? 'Failed to load the payroll run',
                action: OutlinedButton.icon(
                  onPressed: provider.load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ),
        );
      }
      return _plainScaffold(
        const GenericSkeletonLoader(itemCount: 5, itemHeight: 130),
      );
    }

    final can = provider.permissions;
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: _back,
            ),
            title: run.runName.isEmpty ? 'Payroll Run' : run.runName,
            subtitle: '${run.companyName} | ${run.payPeriodName}',
            actions: _appBarActions(provider, run),
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                // Four tabs, one of them long: the bar scrolls, not clips.
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'Overview', icon: Icons.dashboard_outlined),
                  TabHeader(
                    title: 'Accounting',
                    icon: Icons.description_outlined,
                  ),
                  TabHeader(
                    title: 'Bank Advices',
                    icon: Icons.mail_outline_rounded,
                  ),
                  TabHeader(
                    title: 'Employees & Exceptions',
                    icon: Icons.groups_outlined,
                  ),
                ],
              ),
            ),
          ),
        ],
        body: SafeArea(
          top: false,
          child: TabBarView(
            controller: _tabController,
            children: [
              PayrollRunOverviewTab(
                onRefresh: _refresh,
                onOpenTab: _tabController.animateTo,
                onEdit: () => _edit(run),
                onDelete: () => _confirmDelete(run),
                onHistory: () => _openHistory(run),
                onOpenDisbursement: _openDisbursement,
                onAssignCostCenters: () => _assignCostCenters(run),
                onShowLocations: () => _sheet<void>(
                  PayrollRunLocationsSheet(locations: run.locationNames),
                ),
              ),
              PayrollRunAccountingTab(onRefresh: _refresh),
              PayrollRunAdvicesTab(
                onRefresh: _refresh,
                onGenerate: run.canMarkAsPaid && can.canGenerateAdvice
                    ? () => _generateAdvice(run)
                    : null,
              ),
              PayrollRunExceptionsTab(onRefresh: _refresh),
            ],
          ),
        ),
      ),
    );
  }
}
