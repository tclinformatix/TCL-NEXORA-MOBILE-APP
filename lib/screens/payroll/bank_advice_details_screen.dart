import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/bank_advice_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/bank_advice_details_provider.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/bank_advice_widgets.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// One salary advice letter: what the bank was told to pay, and to whom.
///
/// Two tabs — the letter's **Details** (its fields, the payroll it belongs to,
/// the total) and its **Schedule** (one card per employee). The schedule is
/// read-only on purpose: its figures come from payroll, and a letter whose
/// amounts could be typed over would stop being evidence of what payroll
/// calculated. To change who is on it, delete the draft and raise it again.
///
/// The app bar opens the letter as a PDF, marks it as issued (which freezes
/// it), cancels it or deletes a draft. Paying against an issued letter happens
/// on the run's Payroll Disbursement page, one tap away.
class BankAdviceDetailsScreen extends StatelessWidget {
  final int adviceId;

  const BankAdviceDetailsScreen({super.key, required this.adviceId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => BankAdviceDetailsProvider(
        repository: context.read<BankAdviceRepository>(),
        adviceId: adviceId,
      ),
      child: const _DetailsView(),
    );
  }
}

class _DetailsView extends StatefulWidget {
  const _DetailsView();

  @override
  State<_DetailsView> createState() => _DetailsViewState();
}

class _DetailsViewState extends State<_DetailsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _load();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final provider = context.read<BankAdviceDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetch();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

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

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _confirmIssue(BankAdviceDetailsProvider provider) async {
    final advice = provider.advice;
    if (advice == null) return;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.mark_email_read_outlined,
        primaryColor: AppTheme.primaryColor,
        title: 'Mark as Issued',
        subtitle:
            'Confirm the letter has been handed to the bank. The figures are '
            'frozen after this — the bank is working from them.',
        content: Text(
          advice.referenceNo,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: false,
        confirmLabel: 'Mark as Issued',
        confirmIcon: Icons.check_rounded,
        onConfirm: () {
          Navigator.pop(dialogContext);
          provider.issue();
        },
      ),
    );
  }

  Future<void> _confirmCancel(BankAdviceDetailsProvider provider) async {
    final advice = provider.advice;
    if (advice == null) return;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.cancel_outlined,
        primaryColor: AppTheme.dangerColor,
        title: 'Cancel Advice',
        subtitle:
            'The reference number stays used, so the register still shows what '
            'happened. Raise a new advice to replace it.',
        content: Text(
          advice.referenceNo,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        confirmLabel: 'Cancel Advice',
        confirmIcon: Icons.close_rounded,
        onConfirm: () {
          Navigator.pop(dialogContext);
          provider.cancel();
        },
      ),
    );
  }

  Future<void> _confirmDelete(BankAdviceDetailsProvider provider) async {
    final advice = provider.advice;
    if (advice == null) return;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Bank Advice',
        subtitle:
            'Delete this draft? Nothing has been given to the bank yet. To '
            'change who is on it, raise it again from the payroll run.',
        content: Text(
          advice.referenceNo,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final deleted = await provider.delete();
          if (deleted && mounted) _back();
        },
      ),
    );
  }

  void _openDisbursement(BankAdviceModel advice) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payrollDisbursementDetails,
      arguments: advice.payrollRunId,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BankAdviceDetailsProvider>();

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
                PermissionFeature.bankAdvice,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final advice = provider.advice;
    if (provider.status == DataUiStatus.error || advice == null) {
      return _plainScaffold(
        provider.status == DataUiStatus.error
            ? CustomScrollView(
                slivers: [
                  PayrollListMessage(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load the bank advice',
                    message: provider.error ?? 'Failed to load the bank advice',
                    action: OutlinedButton.icon(
                      onPressed: provider.fetch,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ),
                ],
              )
            : const GenericSkeletonLoader(itemCount: 5, itemHeight: 130),
      );
    }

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
            title: 'Bank Advice',
            subtitle: advice.referenceNo,
            actions: buildDetailsAppBarActions(
              actions: [
                DetailsBarAction(
                  label: 'Open letter',
                  icon: Icons.picture_as_pdf_outlined,
                  onPressed: provider.openLetter,
                ),
                if (provider.canIssue)
                  DetailsBarAction(
                    label: 'Mark as issued',
                    icon: Icons.mark_email_read_outlined,
                    loading: provider.acting,
                    onPressed: provider.acting
                        ? null
                        : () => _confirmIssue(provider),
                  ),
                if (provider.canCancel)
                  DetailsBarAction(
                    label: 'Cancel advice',
                    icon: Icons.cancel_outlined,
                    color: AppTheme.dangerColor,
                    onPressed: provider.acting
                        ? null
                        : () => _confirmCancel(provider),
                  ),
                if (provider.canDelete)
                  DetailsBarAction(
                    label: 'Delete',
                    icon: Icons.delete_outline_rounded,
                    color: AppTheme.dangerColor,
                    onPressed: provider.acting
                        ? null
                        : () => _confirmDelete(provider),
                  ),
              ],
            ),
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                tabs: [
                  const TabHeader(
                    title: 'Details',
                    icon: Icons.description_outlined,
                  ),
                  TabHeader(
                    title: 'Schedule (${advice.lines.length})',
                    icon: Icons.table_rows_outlined,
                  ),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _DetailsTab(
              advice: advice,
              canOpenDisbursement: provider.canOpenDisbursement,
              onOpenDisbursement: () => _openDisbursement(advice),
              onRefresh: () => provider.fetch(silent: true),
            ),
            _ScheduleTab(
              advice: advice,
              onRefresh: () => provider.fetch(silent: true),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Details ─────────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final BankAdviceModel advice;
  final bool canOpenDisbursement;
  final VoidCallback onOpenDisbursement;
  final Future<void> Function() onRefresh;

  const _DetailsTab({
    required this.advice,
    required this.canOpenDisbursement,
    required this.onOpenDisbursement,
    required this.onRefresh,
  });

  String _or(String value, [String fallback = '—']) =>
      value.isEmpty ? fallback : value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final missing = advice.linesMissingAccount.length;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (missing > 0) ...[
            PayrollNote(
              icon: Icons.warning_amber_rounded,
              color: Colors.orange,
              text:
                  '$missing employee${missing == 1 ? ' has' : 's have'} no bank '
                  'account number on record. The bank cannot credit '
                  '${missing == 1 ? 'that row' : 'those rows'}. Add the account '
                  'numbers on the employee’s payment method, then raise the '
                  'advice again.',
            ),
            const SizedBox(height: 12),
          ],
          InfoCardDetailed(
            icon: Icons.mail_outline_rounded,
            color: AppTheme.primaryColor,
            title: 'Advice',
            rows: [
              InfoRow(
                icon: Icons.tag_rounded,
                label: 'Reference No',
                value: _or(advice.referenceNo),
              ),
              InfoRow(
                icon: Icons.event_outlined,
                label: 'Advice Date',
                value: payrollDate(advice.adviceDate),
              ),
              InfoRow(
                icon: Icons.flag_outlined,
                label: 'Status',
                valueWidget: Align(
                  alignment: Alignment.centerRight,
                  child: BankAdviceStatusChip(
                    status: advice.status,
                    label: advice.statusLabel,
                  ),
                ),
              ),
              InfoRow(
                icon: Icons.short_text_rounded,
                label: 'Purpose',
                value: _or(advice.purpose),
              ),
              InfoRow(
                icon: Icons.account_balance_outlined,
                label: 'Bank',
                value: _or(advice.bankName),
              ),
              InfoRow(
                icon: Icons.apartment_rounded,
                label: 'Branch',
                value: _or(advice.branchName),
              ),
              InfoRow(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Debit Account',
                value: _or(advice.companyAccountNo),
              ),
              InfoRow(
                icon: Icons.person_outline_rounded,
                label: 'Addressed To',
                value: _or(advice.recipientDesignation),
              ),
              InfoRow(
                icon: Icons.draw_outlined,
                label: 'Signed By',
                value: _or(advice.signatoryName),
              ),
              InfoRow(
                icon: Icons.badge_outlined,
                label: 'Designation',
                value: _or(advice.signatoryDesignation),
              ),
              InfoRow(
                icon: Icons.place_outlined,
                label: 'Locations',
                value: advice.coverage,
              ),
              InfoRow(
                icon: Icons.description_outlined,
                label: 'Layout',
                value: advice.layoutLabel,
              ),
            ],
          ),
          const SizedBox(height: 12),
          InfoCardDetailed(
            icon: Icons.payments_outlined,
            color: Colors.green,
            title: 'Payroll',
            rows: [
              InfoRow(
                icon: Icons.event_note_outlined,
                label: 'Pay Period',
                value: _or(advice.payPeriodName),
              ),
              InfoRow(
                icon: Icons.account_tree_outlined,
                label: 'Payroll Run',
                value: _or(advice.runName),
              ),
              InfoRow(
                icon: Icons.receipt_long_outlined,
                label: 'Payment Batch',
                value: _or(advice.disbursementBatchSeq, 'Not disbursed yet'),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: advice.payrollRunId == 0
                        ? null
                        : () => AppRoutes.navigatorKey.currentState?.pushNamed(
                            AppRoutes.payrollRunDetails,
                            arguments: advice.payrollRunId,
                          ),
                    icon: const Icon(Icons.arrow_outward_rounded),
                    label: const Text('Open Payroll Run'),
                  ),
                  if (canOpenDisbursement && advice.payrollRunId != 0)
                    OutlinedButton.icon(
                      onPressed: onOpenDisbursement,
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Open in Disbursement'),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          InfoCardDetailed(
            icon: Icons.summarize_outlined,
            color: Colors.indigo,
            title: 'Total',
            rows: [
              InfoRow(
                icon: Icons.groups_outlined,
                label: 'Employees',
                value: '${advice.lines.length}',
              ),
              InfoRow(
                icon: Icons.payments_outlined,
                label: 'Total',
                valueWidget: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    payrollMoney(advice.totalAmount),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ),
              if (advice.amountInWords.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(
                    advice.amountInWords,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
          if (advice.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            InfoCardDetailed(
              icon: Icons.sticky_note_2_outlined,
              color: Colors.blueGrey,
              title: 'Notes',
              rows: [Text(advice.notes, style: theme.textTheme.bodySmall)],
            ),
          ],
        ],
      ),
    );
  }
}

// ── Schedule ────────────────────────────────────────────────────────────────

class _ScheduleTab extends StatelessWidget {
  final BankAdviceModel advice;
  final Future<void> Function() onRefresh;

  const _ScheduleTab({required this.advice, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = advice.lines;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Text(
                'What the bank was told to credit, as it stood when the '
                'advice was raised.',
                style: theme.textTheme.labelLarge,
              ),
            ),
          ),
          if (lines.isEmpty)
            const PayrollListMessage(
              icon: Icons.group_off_outlined,
              title: 'No Employees',
              message: 'This advice has no employees on it.',
            )
          else ...[
            SliverList.builder(
              itemCount: lines.length,
              itemBuilder: (context, index) =>
                  BankAdviceLineCard(line: lines[index]),
            ),
            SliverToBoxAdapter(
              child: Card(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Total · ${lines.length} employee${lines.length == 1 ? '' : 's'}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        payrollMoney(advice.totalAmount),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
