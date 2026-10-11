import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/salaryAdvanceProviders/my_early_payouts_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/permission_registry.dart';
import 'early_payouts_list_screen.dart';
import 'modals/early_payout_form_modal.dart';

/// The signed-in employee's early payout requests. The list, its filters and the
/// create action are [EarlyPayoutsListScreen], shared with Employee Early
/// Payouts; this only supplies the self-service provider, routes and create call
/// (which needs no employee: a request is always the signed-in employee's own).
class MyEarlyPayoutsScreen extends StatelessWidget {
  const MyEarlyPayoutsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyEarlyPayoutsProvider>();
    return EarlyPayoutsListScreen(
      provider: provider,
      title: 'My Early Payouts',
      searchHint: 'Search early payouts...',
      filtersTooltip: 'Early Payout Filters',
      currentRoute: AppRoutes.myEarlyPayouts,
      detailsRoute: AppRoutes.myEarlyPayoutDetails,
      permissionFeature: PermissionFeature.myEarlyPayouts,
      createModalBuilder: (_) => EarlyPayoutFormModal.create(
        provider: provider,
        defaultCompanyId: provider.selectedCompanyId,
      ),
      createRequest: (result) async {
        final payrollRunId = result.payrollRunId;
        if (payrollRunId == null) return null;
        return provider.createRequest(
          payrollRunId: payrollRunId,
          reason: result.reason,
          remarks: result.remarks,
        );
      },
    );
  }
}
