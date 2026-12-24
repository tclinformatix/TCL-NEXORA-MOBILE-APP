import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/working_location_transfer_models.dart';
import '../../providers/employeeProviders/employee_working_location_transfers_provider.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/working_location_transfer_form_modal.dart';
import 'employee_working_location_transfer_details_screen.dart';
import 'working_location_transfer_details_screen.dart';
import 'working_location_transfers_list_screen.dart';

/// Working location transfers of every employee, as HR manages them. The list, its
/// Status filter, search and the create action are
/// [WorkingLocationTransfersListScreen], shared with My Working Location Transfer
/// Requests; this adds the Company, Employee, Current Location and Transferred
/// Location filters (the lookups are scoped on the company), the employee-picking
/// create form, the audit history (model-wide from the FAB, per transfer from each
/// card) and whose transfer a card is.
class EmployeeWorkingLocationTransferManagementScreen extends StatefulWidget {
  const EmployeeWorkingLocationTransferManagementScreen({super.key});

  @override
  State<EmployeeWorkingLocationTransferManagementScreen> createState() =>
      _EmployeeWorkingLocationTransferManagementScreenState();
}

class _EmployeeWorkingLocationTransferManagementScreenState
    extends State<EmployeeWorkingLocationTransferManagementScreen> {
  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _filterCompanySearchController = TextEditingController();
  final _filterEmployeeSearchController = TextEditingController();
  final _filterCurrentLocationSearchController = TextEditingController();
  final _filterTransferredLocationSearchController = TextEditingController();
  final Map<TextEditingController, Timer?> _timers = {};

  @override
  void initState() {
    super.initState();
    _bind(
      _filterEmployeeSearchController,
      (p, q) => p.searchFilterEmployees(q),
    );
    _bind(
      _filterCurrentLocationSearchController,
      (p, q) => p.searchFilterCurrentLocations(q),
    );
    _bind(
      _filterTransferredLocationSearchController,
      (p, q) => p.searchFilterTransferredLocations(q),
    );
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer?.cancel();
    }
    _filterCompanySearchController.dispose();
    _filterEmployeeSearchController.dispose();
    _filterCurrentLocationSearchController.dispose();
    _filterTransferredLocationSearchController.dispose();
    super.dispose();
  }

  void _bind(
    TextEditingController controller,
    Future<void> Function(EmployeeWorkingLocationTransfersProvider, String)
    search,
  ) {
    controller.addListener(() {
      _timers[controller]?.cancel();
      _timers[controller] = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(
          context.read<EmployeeWorkingLocationTransfersProvider>(),
          controller.text,
        );
      });
    });
  }

  void _clearFilterSearches() {
    _filterCompanySearchController.clear();
    _filterEmployeeSearchController.clear();
    _filterCurrentLocationSearchController.clear();
    _filterTransferredLocationSearchController.clear();
  }

  void _openModelHistory() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeWorkingLocationTransferModelHistory,
        fallbackModelName: 'Working Location Transfer',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(WorkingLocationTransferListItem transfer) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeWorkingLocationTransfersProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(transfer.id.toString(), force: true),
          title: 'Working Location Transfer History',
          moduleHeaderWidget: Text(
            transfer.employee.displayName,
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
    final provider = context.watch<EmployeeWorkingLocationTransfersProvider>();
    final repository = context
        .read<EmployeeWorkingLocationTransferRepository>();
    return WorkingLocationTransfersListScreen(
      pickControllers: {
        'employee': _filterEmployeeSearchController,
        'currentLocation': _filterCurrentLocationSearchController,
        'transferredLocation': _filterTransferredLocationSearchController,
      },
      provider: provider,
      title: 'Working Location Transfers',
      subtitle: provider.selectedCompany?.name,
      searchHint: 'Search by name or employee ID...',
      filtersTooltip: 'Transfer Filters',
      emptyMessage: 'No working location transfers have been filed yet.',
      currentRoute: AppRoutes.employeeWorkingLocationTransferManagement,
      detailsRoute: AppRoutes.employeeWorkingLocationTransferDetails,
      permissionFeature:
          PermissionFeature.employeeWorkingLocationTransferManagement,
      showEmployee: true,
      canCreateNow: provider.selectedCompanyId != null,
      detailsArguments: (id) => WorkingLocationTransferDetailsArgs(
        transferId: id,
        companyId: provider.selectedCompanyId,
      ),
      detailsBuilder: (_, id) => EmployeeWorkingLocationTransferDetailsScreen(
        args: WorkingLocationTransferDetailsArgs(
          transferId: id,
          companyId: provider.selectedCompanyId,
        ),
      ),
      selectionScope: () => provider.selectedCompanyId,
      createModalBuilder: (_, save) => WorkingLocationTransferFormModal(
        locationSource: repository,
        onSave: save,
        employeeSource: repository,
        companyId: provider.selectedCompanyId,
        companies: provider.companies,
        forHr: true,
      ),
      createTransfer: provider.createTransfer,
      leadingFilters: (width) => [
        CompanyFilterDropdown<EmployeeCompanyOption>(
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
            _clearFilterSearches();
          },
        ),
        EntityFilterDropdown<WorkingLocationTransferEmployeeOption>(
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
        EntityFilterDropdown<WorkingLocationTransferLocation>(
          isDense: true,
          label: 'Current Location',
          icon: Icons.location_on_outlined,
          width: width,
          defaultValue: 'All Current Locations',
          enabled: provider.selectedCompanyId != null,
          disabledHint: 'Select a company first',
          items: provider.filterCurrentLocations,
          displayText: (location) => location.label,
          idOf: (location) => location.id,
          selectedId: provider.selectedCurrentLocationId,
          searchController: _filterCurrentLocationSearchController,
          hasMore: provider.filterCurrentLocationsHasMore,
          isLoadingMore: provider.filterCurrentLocationsLoadingMore,
          onLoadMore: provider.loadMoreFilterCurrentLocations,
          onChanged: (id) {
            provider.selectCurrentLocation(id as int?);
            _filterCurrentLocationSearchController.clear();
          },
        ),
        EntityFilterDropdown<WorkingLocationTransferLocation>(
          isDense: true,
          label: 'Transferred Location',
          icon: Icons.pin_drop_outlined,
          width: width,
          defaultValue: 'All Destinations',
          enabled: provider.selectedCompanyId != null,
          disabledHint: 'Select a company first',
          items: provider.filterTransferredLocations,
          displayText: (location) => location.label,
          idOf: (location) => location.id,
          selectedId: provider.selectedTransferredLocationId,
          searchController: _filterTransferredLocationSearchController,
          hasMore: provider.filterTransferredLocationsHasMore,
          isLoadingMore: provider.filterTransferredLocationsLoadingMore,
          onLoadMore: provider.loadMoreFilterTransferredLocations,
          onChanged: (id) {
            provider.selectTransferredLocation(id as int?);
            _filterTransferredLocationSearchController.clear();
          },
        ),
      ],
      // The company, employee and location picks are put back by the reset, so
      // their search boxes are cleared with them.
      onFiltersReset: _clearFilterSearches,
      extraFabActions: [
        if (provider.hasAuditViewModelPermission)
          ActionButton(
            onPressed: _openModelHistory,
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View Transfer Audit History',
          ),
      ],
      onViewHistory: provider.hasAuditViewPermission ? _openHistoryById : null,
    );
  }
}
