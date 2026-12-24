import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/resignation_models.dart';
import '../../providers/offboardingProviders/employee_resignations_provider.dart';
import '../../repositories/offboardingRepositories/employee_resignation_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/general/expandable_fab.dart';
import 'employee_resignation_details_screen.dart';
import 'modals/resignation_form_modal.dart';
import 'resignations_list_screen.dart';

/// Resignation requests of every employee, as HR manages them. The list, its
/// Reason / Status filters, search and the create action are
/// [ResignationsListScreen], shared with My Resignation Requests; this adds the
/// Company, Employee and Notice Period Type filters (the lookups are scoped on the
/// company), the employee-picking create form, the audit history (model-wide from
/// the FAB, per request from each card) and whose resignation a card is.
class EmployeeResignationManagementScreen extends StatefulWidget {
  const EmployeeResignationManagementScreen({super.key});

  @override
  State<EmployeeResignationManagementScreen> createState() =>
      _EmployeeResignationManagementScreenState();
}

class _EmployeeResignationManagementScreenState
    extends State<EmployeeResignationManagementScreen> {
  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _filterCompanySearchController = TextEditingController();
  final _filterEmployeeSearchController = TextEditingController();
  final _filterPolicySearchController = TextEditingController();
  Timer? _filterEmployeeSearchDebounce;
  Timer? _filterPolicySearchDebounce;

  @override
  void initState() {
    super.initState();
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);
    _filterPolicySearchController.addListener(_onFilterPolicySearchChanged);
  }

  @override
  void dispose() {
    _filterCompanySearchController.dispose();
    _filterEmployeeSearchController.dispose();
    _filterPolicySearchController.dispose();
    _filterEmployeeSearchDebounce?.cancel();
    _filterPolicySearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterEmployeeSearchChanged() {
    _filterEmployeeSearchDebounce?.cancel();
    _filterEmployeeSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<EmployeeResignationsProvider>().searchFilterEmployees(
          _filterEmployeeSearchController.text,
        );
      },
    );
  }

  void _onFilterPolicySearchChanged() {
    _filterPolicySearchDebounce?.cancel();
    _filterPolicySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeResignationsProvider>().searchFilterPolicies(
        _filterPolicySearchController.text,
      );
    });
  }

  void _openModelHistory() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeResignationModelHistory,
        fallbackModelName: 'Resignation',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(ResignationListItemModel resignation) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeResignationsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(resignation.id, force: true),
          title: 'Resignation History',
          moduleHeaderWidget: Text(
            resignation.employee.displayName,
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
    final provider = context.watch<EmployeeResignationsProvider>();
    final repository = context.read<EmployeeResignationRepository>();
    return ResignationsListScreen(
      pickControllers: {
        'employee': _filterEmployeeSearchController,
        'policy': _filterPolicySearchController,
      },
      provider: provider,
      title: 'Employee Resignation Management',
      subtitle: provider.selectedCompany?.name,
      searchHint: 'Search by name or employee ID...',
      filtersTooltip: 'Resignation Filters',
      emptyMessage: 'No resignation requests have been filed yet.',
      currentRoute: AppRoutes.employeeResignationManagement,
      detailsRoute: AppRoutes.employeeResignationDetails,
      permissionFeature: PermissionFeature.employeeResignationManagement,
      showEmployee: true,
      showReasonFilter: true,
      canCreateNow: provider.selectedCompanyId != null,
      detailsBuilder: (_, id) =>
          EmployeeResignationDetailsScreen(resignationId: id),
      selectionScope: () => provider.selectedCompanyId,
      createModalBuilder: (_, save) => ResignationFormModal(
        onSave: save,
        policySource: repository,
        employeeSource: repository,
        reasons: provider.reasons,
        companyId: provider.selectedCompanyId,
        companies: provider.companies,
        forHr: true,
      ),
      createResignation: provider.createResignation,
      leadingFilters: (width) => [
        CompanyFilterDropdown<OffboardingCompanyModel>(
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
            _filterPolicySearchController.clear();
          },
        ),
        EntityFilterDropdown<OffboardingEmployeeOption>(
          isDense: true,
          label: 'Employee',
          icon: Icons.badge_outlined,
          width: width,
          defaultValue: 'All Employees',
          enabled: provider.selectedCompanyId != null,
          disabledHint: 'Select a company first',
          items: provider.filterEmployees,
          displayText: (employee) => employee.label,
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
        EntityFilterDropdown<OffboardingNoticePolicyOption>(
          isDense: true,
          label: 'Notice Period Type',
          icon: Icons.policy_outlined,
          width: width,
          defaultValue: 'All Notice Period Types',
          enabled: provider.selectedCompanyId != null,
          disabledHint: 'Select a company first',
          items: provider.filterPolicies,
          displayText: (policy) => policy.name,
          idOf: (policy) => policy.id,
          selectedId: provider.selectedPolicyId,
          searchController: _filterPolicySearchController,
          hasMore: provider.filterPoliciesHasMore,
          isLoadingMore: provider.filterPoliciesLoadingMore,
          onLoadMore: provider.loadMoreFilterPolicies,
          onChanged: (id) {
            provider.selectPolicy(id as int?);
            _filterPolicySearchController.clear();
          },
        ),
      ],
      // The company, employee and policy picks are put back by the reset, so
      // their search boxes are cleared with them.
      onFiltersReset: () {
        _filterCompanySearchController.clear();
        _filterEmployeeSearchController.clear();
        _filterPolicySearchController.clear();
      },
      extraFabActions: [
        if (provider.hasAuditViewModelPermission)
          ActionButton(
            onPressed: _openModelHistory,
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View Resignation Audit History',
          ),
      ],
      onViewHistory: provider.hasAuditViewPermission ? _openHistoryById : null,
    );
  }
}
