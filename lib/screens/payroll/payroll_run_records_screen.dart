import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'payroll_run_overview_tab.dart'
    show PayrollEmergencyBanner, PayrollSyncIssuesBanner;
import 'payroll_run_sheet_screen.dart';
import 'payroll_run_summary_screen.dart';
import 'utils/payroll_disbursement_widgets.dart';
import 'utils/payroll_settings_utils.dart';

/// A run's **Payroll Run Records**. The web puts the Summary of Salary and the
/// Payroll Spreadsheet View in two tabs; here each is a tile that opens its
/// own screen, with the run's "inputs changed since it was calculated" warning
/// underneath.
///
/// The screen's [PayrollRunDetailsProvider] is route-scoped like the run page's
/// and is handed to the sheet, which needs the run's status, locations and the
/// user's permissions.
class PayrollRunRecordsScreen extends StatelessWidget {
  final int runId;

  const PayrollRunRecordsScreen({super.key, required this.runId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PayrollRunDetailsProvider(
        repository: context.read<PayrollRunRepository>(),
        runId: runId,
      ),
      child: const _PayrollRunRecordsView(),
    );
  }
}

class _PayrollRunRecordsView extends StatefulWidget {
  const _PayrollRunRecordsView();

  @override
  State<_PayrollRunRecordsView> createState() => _PayrollRunRecordsViewState();
}

class _PayrollRunRecordsViewState extends State<_PayrollRunRecordsView> {
  PayrollRunDetailsProvider get _provider =>
      context.read<PayrollRunDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = _provider;
      await provider.checkPermissions(context: context, forceRefresh: true);
      if (!mounted || !provider.hasViewPermission) return;
      await _load();
    });
  }

  /// The run, then the warning that reads its status. The page needs nothing
  /// else of the run's page, so it asks for nothing else.
  Future<void> _load() async {
    final provider = _provider;
    await provider.fetchDetails(silent: true);
    await Future.wait([provider.fetchSyncIssues(), provider.fetchEmergency()]);
  }

  Future<void> _refresh() async {
    await _load();
    if (!mounted) return;
    final error = _provider.detailsError;
    if (error != null) CustomToast.showToast(error, type: ToastType.error);
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  Future<void> _openSummary(PayrollRunDetail run) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'payroll-run-summary'),
        builder: (_) => PayrollRunSummaryScreen(runId: run.id),
      ),
    );
  }

  Future<void> _openSheet(PayrollRunDetail run) async {
    final provider = _provider;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'payroll-run-sheet'),
        builder: (_) => ChangeNotifierProvider.value(
          value: provider,
          child: PayrollRunSheetScreen(runId: run.id),
        ),
      ),
    );
    // The sheet's edits and recalculations change what the warning reads.
    if (mounted) await _load();
  }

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
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ),
        );
      }
      return _plainScaffold(
        const GenericSkeletonLoader(itemCount: 3, itemHeight: 72),
      );
    }

    final can = provider.permissions;
    final locked = run.isCalculating;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: _back,
              ),
              title: 'Payroll Run Records',
              subtitle: '${run.runName} | ${run.companyName}',
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              sliver: SliverList.list(
                children: [
                  if (locked)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'This run is being calculated. The records open '
                        'again when it finishes.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                  PayrollSettingsNavTile(
                    icon: Icons.summarize_outlined,
                    color: AppTheme.primaryColor,
                    title: 'Summary',
                    subtitle: 'The Summary of Salary, location by location',
                    onTap: locked ? null : () => _openSummary(run),
                  ),
                  const SizedBox(height: 12),
                  PayrollSettingsNavTile(
                    icon: Icons.grid_on_rounded,
                    color: Colors.teal,
                    title: 'Payroll Spreadsheet View',
                    subtitle: can.update
                        ? 'Every employee\'s record, editable cell by cell'
                        : 'Every employee\'s record',
                    onTap: locked ? null : () => _openSheet(run),
                  ),
                  if (!(provider.syncIssues?.isEmpty ?? true)) ...[
                    const SizedBox(height: 12),
                    PayrollSyncIssuesBanner(
                      issues: provider.syncIssues!,
                      canRecalculate: run.canRecalculate && can.calculate,
                      canDismiss: can.update,
                    ),
                  ],
                  // Emergency advance requests this run should pay or wait on.
                  if (!(provider.emergency?.isEmpty ?? true)) ...[
                    const SizedBox(height: 12),
                    PayrollEmergencyBanner(records: provider.emergency!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
