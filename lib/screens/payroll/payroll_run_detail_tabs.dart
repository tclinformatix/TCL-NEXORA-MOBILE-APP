import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'payroll_disbursement_ledger_tabs.dart';
import 'utils/payroll_disbursement_cards.dart';
import 'utils/payroll_disbursement_widgets.dart';
import 'utils/payroll_run_widgets.dart';

/// The **Accounting** tab: what this run put in the general ledger. The
/// accrual posts in the background on approval, so this is where a failure
/// becomes visible — with a Retry for whoever may finalize. Below it, the
/// paper trail: run → accrual → advice → payment batch → voucher.
class PayrollRunAccountingTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const PayrollRunAccountingTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunDetailsProvider>();
    final run = provider.details!;
    final loading =
        provider.vouchersStatus == DataUiStatus.initial ||
        (provider.vouchersStatus == DataUiStatus.loading &&
            provider.vouchers == null);
    final vouchers = provider.vouchers ?? const PayrollRunVouchers();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: loading
          ? const GenericSkeletonLoader(itemCount: 3, itemHeight: 130)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                PayrollLedgerVouchersCard(
                  vouchers: vouchers,
                  retrying: provider.isRetryingVouchers,
                  onRetry: provider.permissions.finalize
                      ? provider.retryVouchers
                      : null,
                ),
                const SizedBox(height: 12),
                PayrollLinkedDocumentsCard(
                  runName: run.runName.isEmpty ? 'This run' : run.runName,
                  periodName: run.payPeriodName,
                  vouchers: vouchers,
                  advices: provider.advices,
                ),
              ],
            ),
    );
  }
}

/// The **Bank Advices** tab: the salary letters raised against this run —
/// what the bank was told to pay. A letter opens on its own page; raising one
/// (the FAB) is offered once the run is approved, since an advice for
/// unapproved figures instructs a payment that may still change under it.
class PayrollRunAdvicesTab extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final VoidCallback? onGenerate;

  const PayrollRunAdvicesTab({
    super.key,
    required this.onRefresh,
    this.onGenerate,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunDetailsProvider>();
    final status = provider.advicesStatus;
    final advices = provider.advices;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: onGenerate == null
          ? null
          : FloatingActionButton.extended(
              onPressed: onGenerate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Generate'),
            ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          slivers: [
            if ((status == DataUiStatus.initial ||
                    status == DataUiStatus.loading) &&
                advices.isEmpty)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 4, itemHeight: 130),
              )
            else if (advices.isEmpty)
              const PayrollListMessage(
                icon: Icons.mail_outline_rounded,
                title: 'No Bank Advice',
                message:
                    'No salary advice has been raised for this run. Generate '
                    'one per location, then hand it to the bank before '
                    'disbursing.',
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 8, bottom: 88),
                sliver: SliverList.builder(
                  itemCount: advices.length,
                  itemBuilder: (context, index) {
                    final advice = advices[index];
                    return PayrollAdviceCard(
                      advice: advice,
                      onTap: () async {
                        await AppRoutes.navigatorKey.currentState?.pushNamed(
                          AppRoutes.bankAdviceDetails,
                          arguments: advice.id,
                        );
                        // It may have been issued, cancelled or deleted there.
                        if (context.mounted) await provider.fetchAdvices();
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The **Employees & Exceptions** tab: who the run applies a rebate for, and
/// whose loans it skips — each list searchable by id or name.
class PayrollRunExceptionsTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const PayrollRunExceptionsTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final run = context.watch<PayrollRunDetailsProvider>().details!;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _EmployeeListCard(
            icon: Icons.percent_rounded,
            title: 'Apply Rebate for Employees',
            employees: run.rebateEmployees,
            calculating: run.isCalculating,
            emptyText: 'No employees selected for rebate.',
          ),
          const SizedBox(height: 12),
          _EmployeeListCard(
            icon: Icons.skip_next_rounded,
            title: 'Skip Loans for Employees',
            employees: run.skipLoanEmployees,
            calculating: run.isCalculating,
            emptyText: 'No employees skipped for loans.',
          ),
        ],
      ),
    );
  }
}

class _EmployeeListCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final List<PayrollRunEmployeeRef> employees;
  final bool calculating;
  final String emptyText;

  const _EmployeeListCard({
    required this.icon,
    required this.title,
    required this.employees,
    required this.calculating,
    required this.emptyText,
  });

  @override
  State<_EmployeeListCard> createState() => _EmployeeListCardState();
}

class _EmployeeListCardState extends State<_EmployeeListCard> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final term = _search.text.trim().toLowerCase();
    final all = widget.calculating
        ? const <PayrollRunEmployeeRef>[]
        : widget.employees;
    final shown = [
      for (final e in all)
        if (term.isEmpty ||
            e.employeeId.toLowerCase().contains(term) ||
            e.name.toLowerCase().contains(term))
          e,
    ];

    return PayrollRunSection(
      icon: widget.icon,
      title: widget.title,
      trailing: Text('${all.length}', style: theme.textTheme.labelLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (widget.employees.isNotEmpty)
            CustomTextFormField(
              controller: _search,
              isDense: true,
              enabled: !widget.calculating,
              hint: 'Search by ID or name...',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              maxLines: 1,
              onChanged: (_) => setState(() {}),
            ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  widget.calculating
                      ? 'Payroll is currently being calculated.'
                      : (widget.employees.isEmpty
                            ? widget.emptyText
                            : 'No matching employees found.'),
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
          for (final (index, employee) in shown.indexed)
            Row(
              spacing: 10,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '${index + 1}',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employee.name.isEmpty ? '—' : employee.name,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        employee.employeeId,
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
