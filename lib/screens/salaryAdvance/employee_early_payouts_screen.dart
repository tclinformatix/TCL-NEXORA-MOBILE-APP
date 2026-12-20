import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../providers/salaryAdvanceProviders/employee_early_payouts_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/general/expandable_fab.dart';
import 'early_payouts_list_screen.dart';
import 'modals/early_payout_form_modal.dart';
import 'utils/early_payout_prefill.dart';

/// Early payouts of every employee, as HR manages them. The list, its filters
/// and the create action are [EarlyPayoutsListScreen], shared with My Early
/// Payouts; this adds the Employee filter (scoped on the payroll run, so
/// disabled until one is selected), the employee-picking create form, the audit
/// history (model-wide from the FAB, per request from each card) and whose
/// request a card is.
///
/// A [prefill] (route argument, see [EarlyPayoutPrefill]) opens the create form
/// with the run and employee already chosen — how Salary Advance Management
/// sends HR here when an employee's payroll is approved.
class EmployeeEarlyPayoutsScreen extends StatefulWidget {
  final EarlyPayoutPrefill? prefill;

  const EmployeeEarlyPayoutsScreen({super.key, this.prefill});

  @override
  State<EmployeeEarlyPayoutsScreen> createState() =>
      _EmployeeEarlyPayoutsScreenState();
}

class _EmployeeEarlyPayoutsScreenState
    extends State<EmployeeEarlyPayoutsScreen> {
  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _filterEmployeeSearchController = TextEditingController();
  Timer? _filterEmployeeSearchDebounce;

  @override
  void initState() {
    super.initState();
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);
  }

  @override
  void dispose() {
    _filterEmployeeSearchController.dispose();
    _filterEmployeeSearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterEmployeeSearchChanged() {
    _filterEmployeeSearchDebounce?.cancel();
    _filterEmployeeSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<EmployeeEarlyPayoutsProvider>().searchFilterEmployees(
          _filterEmployeeSearchController.text,
        );
      },
    );
  }

  void _openModelHistory() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeEarlyPayoutModelHistory,
        fallbackModelName: 'Early Payout',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(MyEarlyPayoutListItemModel request) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeEarlyPayoutsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(requestId: request.id, force: true),
          title: 'Early Payout History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ??
                request.employeeName,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeEarlyPayoutsProvider>();
    return EarlyPayoutsListScreen(
      pickControllers: {'employee': _filterEmployeeSearchController},
      provider: provider,
      title: 'Employee Early Payouts',
      searchHint: 'Search early payouts...',
      filtersTooltip: 'Employee Early Payout Filters',
      currentRoute: AppRoutes.employeeEarlyPayouts,
      detailsRoute: AppRoutes.employeeEarlyPayoutDetails,
      permissionFeature: PermissionFeature.employeeEarlyPayouts,
      showEmployee: true,
      prefill: widget.prefill,
      createModalBuilder: (_, prefill) => EarlyPayoutFormModal.create(
        provider: provider,
        employeeSource: provider,
        defaultCompanyId: provider.selectedCompanyId,
        prefill: prefill,
      ),
      createRequest: (result) async {
        final companyId = result.companyId;
        final employeeId = result.employeeId;
        final payrollRunId = result.payrollRunId;
        if (companyId == null || employeeId == null || payrollRunId == null) {
          return null;
        }
        return provider.createRequest(
          companyId: companyId,
          employeeId: employeeId,
          payrollRunId: payrollRunId,
          reason: result.reason,
          remarks: result.remarks,
        );
      },
      extraRunFilters: (width) => [
        EntityFilterDropdown<EarlyPayoutEmployeeOptionModel>(
          isDense: true,
          label: 'Employee',
          icon: Icons.badge_outlined,
          width: width,
          defaultValue: 'All Employees',
          enabled: provider.canFilterByEmployee,
          disabledHint: 'Select a payroll run first',
          items: provider.filterEmployees,
          displayText: (employee) => employee.displayName,
          idOf: (employee) => employee.employeeId,
          selectedId: provider.selectedEmployeeId,
          searchController: _filterEmployeeSearchController,
          hasMore: provider.filterEmployeesHasMore,
          isLoadingMore: provider.filterEmployeesLoadingMore,
          onLoadMore: provider.loadMoreFilterEmployees,
          onChanged: (id) {
            provider.selectEmployee(id as String?);
            _filterEmployeeSearchController.clear();
          },
        ),
      ],
      // The employee pick belongs to one run, so its search box is cleared with it.
      onRunScopeChanged: _filterEmployeeSearchController.clear,
      extraFabActions: [
        if (provider.hasAuditViewModelPermission)
          ActionButton(
            onPressed: _openModelHistory,
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View Early Payout Audit History',
          ),
      ],
      onViewHistory: provider.hasAuditViewPermission ? _openHistoryById : null,
    );
  }
}
