import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/investmentManagement/investment_models.dart';
import '../../providers/investmentManagementProviders/employee_investments_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/general/expandable_fab.dart';
import 'investments_list_screen.dart';
import 'modals/investment_form_modal.dart';

/// Investment declarations of every employee, as HR manages them. The list, its
/// Fiscal Year / Status filters and the create action are
/// [InvestmentsListScreen], shared with My Investment Requests; this adds the
/// Company and Employee filters (the employee lookup is scoped on the company),
/// the employee-picking create form, the audit history (model-wide from the FAB,
/// per declaration from each card) and whose declaration a card is.
class EmployeeInvestmentManagementScreen extends StatefulWidget {
  const EmployeeInvestmentManagementScreen({super.key});

  @override
  State<EmployeeInvestmentManagementScreen> createState() =>
      _EmployeeInvestmentManagementScreenState();
}

class _EmployeeInvestmentManagementScreenState
    extends State<EmployeeInvestmentManagementScreen> {
  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _filterCompanySearchController = TextEditingController();
  final _filterEmployeeSearchController = TextEditingController();
  Timer? _filterEmployeeSearchDebounce;

  @override
  void initState() {
    super.initState();
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);
  }

  @override
  void dispose() {
    _filterCompanySearchController.dispose();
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
        context.read<EmployeeInvestmentsProvider>().searchFilterEmployees(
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
        baseEndpoint: ApiEndpoints.employeeInvestmentModelHistory,
        fallbackModelName: 'Investment',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(InvestmentListItemModel investment) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeInvestmentsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(
            investmentId: investment.id,
            force: true,
          ),
          title: 'Investment History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ??
                investment.employee.fullName,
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
    final provider = context.watch<EmployeeInvestmentsProvider>();
    return InvestmentsListScreen(
      pickControllers: {'employee': _filterEmployeeSearchController},
      provider: provider,
      title: 'Employee Investment Management',
      subtitle: provider.selectedCompany?.name,
      searchHint: 'Search investments...',
      filtersTooltip: 'Employee Investment Filters',
      emptyMessage: 'No investment declarations have been recorded yet.',
      currentRoute: AppRoutes.employeeInvestmentManagement,
      detailsRoute: AppRoutes.employeeInvestmentDetails,
      permissionFeature: PermissionFeature.employeeInvestmentManagement,
      showEmployee: true,
      createModalBuilder: (_) => InvestmentFormModal.create(
        investmentTypes: provider.investmentTypes,
        employeeSource: provider,
        defaultCompanyId: provider.selectedCompanyId,
      ),
      createInvestment: provider.createInvestment,
      leadingFilters: (width) => [
        CompanyFilterDropdown<InvestmentCompanyModel>(
          isDense: true,
          width: width,
          items: provider.companies,
          displayText: (company) => company.name,
          idOf: (company) => company.id,
          selectedId: provider.selectedCompanyId,
          searchController: _filterCompanySearchController,
          filterLocally: true,
          onChanged: (id) {
            provider.selectCompany(id as int?);
            _filterCompanySearchController.clear();
            _filterEmployeeSearchController.clear();
          },
        ),
        EntityFilterDropdown<InvestmentEmployeeOptionModel>(
          isDense: true,
          label: 'Employee',
          icon: Icons.badge_outlined,
          width: width,
          defaultValue: 'All Employees',
          enabled: provider.selectedCompanyId != null,
          disabledHint: 'Select a company first',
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
      // The company and employee picks are put back by the reset, so their
      // search boxes are cleared with them.
      onFiltersReset: () {
        _filterCompanySearchController.clear();
        _filterEmployeeSearchController.clear();
      },
      extraFabActions: [
        if (provider.hasAuditViewModelPermission)
          ActionButton(
            onPressed: _openModelHistory,
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View Investment Audit History',
          ),
      ],
      onViewHistory: provider.hasAuditViewPermission ? _openHistoryById : null,
    );
  }
}
