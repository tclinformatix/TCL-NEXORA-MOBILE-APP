import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_record_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_records_provider.dart';
import '../../repositories/payrollRepositories/payroll_record_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';

const _skeleton = SliverFillRemaining(
  child: GenericSkeletonLoader(itemCount: 6, itemHeight: 96),
);

Widget _errorMessage(String title, String? message, VoidCallback retry) =>
    PayrollListMessage(
      icon: Icons.error_outline_rounded,
      title: title,
      message: message ?? '',
      action: OutlinedButton.icon(
        onPressed: retry,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Retry'),
      ),
    );

/// Payroll Record Management: pick a run, read what each employee was paid.
class PayrollRecordsScreen extends StatefulWidget {
  const PayrollRecordsScreen({super.key});

  @override
  State<PayrollRecordsScreen> createState() => _PayrollRecordsScreenState();
}

class _PayrollRecordsScreenState extends State<PayrollRecordsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PayrollRecordsProvider>().reset();
      _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<PayrollRecordsProvider>();
    await provider.checkPermissions(context: context);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetch();
  }

  void _open(PayrollRunListItem run) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'payroll-record-list'),
        builder: (_) => PayrollRecordListScreen(run: run),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRecordsProvider>();
    return AppShell(
      currentRoute: AppRoutes.payrollRecords,
      bottomNavBar: provider.runs.isEmpty
          ? null
          : PayrollPageBar(
              currentPage: provider.page.currentPage,
              totalPages: provider.page.totalPages,
              pageSize: provider.page.pageSize,
              isLoading: provider.status == DataUiStatus.loading,
              onGoToPage: provider.goToPage,
              onPageSizeChanged: provider.changePageSize,
            ),
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            const CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Payroll Record Management',
            ),
            ..._slivers(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _slivers(PayrollRecordsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded) return [_skeleton];
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.payrollRecordManagement,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    return [
      SliverToBoxAdapter(
        child: PayrollSearchBar(
          hint: 'Search by run...',
          initialText: provider.searchQuery,
          onSearch: provider.search,
        ),
      ),
      switch (provider.status) {
        DataUiStatus.error => _errorMessage(
          'Could not load the payroll runs',
          provider.error,
          provider.fetch,
        ),
        DataUiStatus.empty => const PayrollListMessage(
          icon: Icons.search_off_rounded,
          title: 'No Payroll Runs',
          message: 'There is no payroll run to show.',
        ),
        DataUiStatus.loaded => SliverPadding(
          padding: const EdgeInsets.only(bottom: 24),
          sliver: SliverList.builder(
            itemCount: provider.runs.length,
            itemBuilder: (context, index) {
              final run = provider.runs[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  onTap: () => _open(run),
                  title: Text(run.runName),
                  subtitle: Text(
                    [
                      run.companyName,
                      run.payPeriodName,
                      '${run.totalEmployees} employees',
                      run.statusLabel,
                    ].where((s) => s.isNotEmpty).join('  •  '),
                  ),
                  trailing: Text(payrollMoney(run.totalNetPay)),
                ),
              );
            },
          ),
        ),
        _ => _skeleton,
      },
    ];
  }
}

/// One run's records, with the totals of everything the search matches.
class PayrollRecordListScreen extends StatelessWidget {
  final PayrollRunListItem run;

  const PayrollRecordListScreen({super.key, required this.run});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PayrollRunRecordListProvider(
        repository: context.read<PayrollRecordRepository>(),
        runId: run.id,
      )..fetch(),
      child: _RecordList(run: run),
    );
  }
}

class _RecordList extends StatelessWidget {
  final PayrollRunListItem run;

  const _RecordList({required this.run});

  void _openRecord(BuildContext context, PayrollRecordRow r) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => PayrollFactSheet(
        title: '${r.employeeName} (${r.employeeId})',
        facts: {
          if (r.designation.isNotEmpty) 'Designation': r.designation,
          if (r.department.isNotEmpty) 'Department': r.department,
          if (r.location.isNotEmpty) 'Location': r.location,
          'Base salary': payrollMoney(r.baseSalary),
          'Allowances': payrollMoney(r.totalAllowances),
          'Gross pay': payrollMoney(r.grossSalary),
          'Attendance deductions': payrollMoney(r.attendanceDeductions),
          'Tax': payrollMoney(r.taxDeductions),
          'Loan': payrollMoney(r.loanDeductions),
          'Advance': payrollMoney(r.advanceDeductions),
          'Total deductions': payrollMoney(r.totalDeductions),
          'Net pay': payrollMoney(r.netSalary),
          'Payment': r.paymentLabel,
          'Still to pay': payrollMoney(r.outstanding),
          'Days worked': '${r.daysWorked}',
          'Days absent': '${r.daysAbsent}',
          'Days on leave': '${r.daysOnLeave}',
          if (r.remarks.isNotEmpty) 'Remarks': r.remarks,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunRecordListProvider>();
    final answer = provider.answer;
    return Scaffold(
      bottomNavigationBar: answer.records.isEmpty
          ? null
          : PayrollPageBar(
              currentPage: provider.page.currentPage,
              totalPages: provider.page.totalPages,
              pageSize: provider.page.pageSize,
              isLoading: provider.status == DataUiStatus.loading,
              onGoToPage: provider.goToPage,
              onPageSizeChanged: provider.changePageSize,
            ),
      body: RefreshIndicator(
        onRefresh: provider.fetch,
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: run.runName,
              subtitle: run.companyName,
            ),
            SliverToBoxAdapter(
              child: PayrollSearchBar(
                hint: 'Search by employee, location or department...',
                initialText: provider.searchQuery,
                onSearch: provider.search,
              ),
            ),
            ...switch (provider.status) {
              DataUiStatus.error => [
                _errorMessage(
                  'Could not load the payroll records',
                  provider.error,
                  provider.fetch,
                ),
              ],
              DataUiStatus.empty => const [
                PayrollListMessage(
                  icon: Icons.search_off_rounded,
                  title: 'No Records',
                  message: 'No payroll record to show for this run.',
                ),
              ],
              DataUiStatus.loaded => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text(
                      'Gross ${payrollMoney(answer.totalGross)}  •  '
                      'Deductions ${payrollMoney(answer.totalDeductions)}  •  '
                      'Net ${payrollMoney(answer.totalNet)}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 24),
                  sliver: SliverList.builder(
                    itemCount: answer.records.length,
                    itemBuilder: (context, index) {
                      final r = answer.records[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: ListTile(
                          onTap: () => _openRecord(context, r),
                          title: Text('${r.employeeName} (${r.employeeId})'),
                          subtitle: Text(
                            [
                              r.designation,
                              r.location,
                              r.paymentLabel,
                            ].where((s) => s.isNotEmpty).join('  •  '),
                          ),
                          trailing: Text(payrollMoney(r.netSalary)),
                        ),
                      );
                    },
                  ),
                ),
              ],
              _ => const [_skeleton],
            },
          ],
        ),
      ),
    );
  }
}
