import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/investmentManagementProviders/my_investments_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import 'investments_list_screen.dart';
import 'modals/investment_form_modal.dart';

/// The signed-in employee's investment declarations. The list, its filters and
/// the create action are [InvestmentsListScreen], shared with Employee Investment
/// Management; this supplies the self-service provider, routes, the Investment
/// Type filter and the create call (which needs no employee: a declaration is
/// always the signed-in employee's own).
class MyInvestmentRequestsScreen extends StatelessWidget {
  const MyInvestmentRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyInvestmentsProvider>();
    return InvestmentsListScreen(
      provider: provider,
      title: 'My Investment Requests',
      searchHint: 'Search investments...',
      filtersTooltip: 'Investment Filters',
      emptyMessage: 'You have not declared any investments yet.',
      currentRoute: AppRoutes.myInvestmentRequests,
      detailsRoute: AppRoutes.myInvestmentRequestDetails,
      permissionFeature: PermissionFeature.myInvestmentRequests,
      createModalBuilder: (_) =>
          InvestmentFormModal.create(investmentTypes: provider.investmentTypes),
      createInvestment: provider.createInvestment,
      leadingFilters: (width) => [
        EntityFilterDropdown<MapEntry<String, String>>(
          isDense: true,
          label: 'Investment Type',
          icon: Icons.trending_up_rounded,
          width: width,
          defaultValue: 'All Investment Types',
          items: provider.investmentTypes.entries.toList(),
          displayText: (entry) => entry.value,
          idOf: (entry) => entry.key,
          selectedId: provider.selectedInvestmentType,
          onChanged: (id) => provider.selectInvestmentType(id as String?),
        ),
      ],
    );
  }
}
