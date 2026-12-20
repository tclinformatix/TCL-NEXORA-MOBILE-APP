import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/loan/loan_repayment_models.dart';
import '../../models/permission_models.dart';
import '../../providers/loanProviders/loan_repayments_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../payroll/utils/payroll_disbursement_utils.dart';
import '../payroll/utils/payroll_disbursement_widgets.dart';

/// Loan Repayments: every amount taken off a loan, newest first. Payroll posts
/// them when a run is approved, so this is a ledger to read, not to edit.
class LoanRepaymentsScreen extends StatefulWidget {
  const LoanRepaymentsScreen({super.key});

  @override
  State<LoanRepaymentsScreen> createState() => _LoanRepaymentsScreenState();
}

class _LoanRepaymentsScreenState extends State<LoanRepaymentsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LoanRepaymentsProvider>().reset();
      _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<LoanRepaymentsProvider>();
    await provider.checkPermissions(context: context);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetch();
  }

  void _openDetails(LoanRepayment r) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _RepaymentDetails(repayment: r),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanRepaymentsProvider>();
    return AppShell(
      currentRoute: AppRoutes.loanRepayments,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            const CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Loan Repayments',
            ),
            ..._slivers(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _slivers(LoanRepaymentsProvider provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 6, itemHeight: 96),
    );
    if (provider.permissionStatus != DataUiStatus.loaded) return [skeleton];
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.loanRepayments,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.status == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the repayments',
          message: provider.error ?? '',
          action: OutlinedButton.icon(
            onPressed: provider.fetch,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.status != DataUiStatus.loaded) return [skeleton];

    final rows = provider.repayments;
    return [
      SliverToBoxAdapter(
        child: PayrollSearchBar(
          hint: 'Search by employee, loan type or pay period...',
          initialText: provider.searchQuery,
          onSearch: provider.search,
        ),
      ),
      if (rows.isEmpty)
        PayrollListMessage(
          icon: provider.isEmptyLedger
              ? Icons.receipt_long_outlined
              : Icons.search_off_rounded,
          title: provider.isEmptyLedger
              ? 'No Repayments Yet'
              : 'No Results Found',
          message: provider.isEmptyLedger
              ? 'A repayment appears here once payroll collects an instalment.'
              : 'No repayment matches your search.',
        )
      else ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              '${rows.length} repayment${rows.length == 1 ? '' : 's'}  •  '
              '${payrollMoney(provider.totalPaid)} collected',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 24),
          sliver: SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final r = rows[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  onTap: () => _openDetails(r),
                  title: Text('${r.employeeName} (${r.employeeId})'),
                  subtitle: Text(
                    [
                      r.loanTypeName,
                      if (r.payPeriodName.isNotEmpty) r.payPeriodName,
                      payrollDate(r.repaymentDate),
                    ].join('  •  '),
                  ),
                  trailing: Text(
                    payrollMoney(r.amountPaid),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ];
  }
}

class _RepaymentDetails extends StatelessWidget {
  final LoanRepayment repayment;

  const _RepaymentDetails({required this.repayment});

  @override
  Widget build(BuildContext context) {
    final r = repayment;
    final rows = {
      'Employee': '${r.employeeName} (${r.employeeId})',
      if (r.designation.isNotEmpty) 'Designation': r.designation,
      if (r.department.isNotEmpty) 'Department': r.department,
      'Loan type': r.loanTypeName,
      if (r.payPeriodName.isNotEmpty) 'Pay period': r.payPeriodName,
      'Repayment date': payrollDate(r.repaymentDate),
      'Amount paid': payrollMoney(r.amountPaid),
      'Principal': payrollMoney(r.principalAmount),
      'Interest': payrollMoney(r.interestAmount),
      if (r.remarks.isNotEmpty) 'Remarks': r.remarks,
    };
    return PayrollFactSheet(title: 'Repayment', facts: rows);
  }
}
