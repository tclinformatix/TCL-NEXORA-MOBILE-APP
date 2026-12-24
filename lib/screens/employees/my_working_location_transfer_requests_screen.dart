import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/employeeProviders/my_working_location_transfers_provider.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/permission_registry.dart';
import 'modals/working_location_transfer_form_modal.dart';
import 'my_working_location_transfer_request_details_screen.dart';
import 'working_location_transfers_list_screen.dart';

/// The signed-in employee's working location transfer requests. The list, its
/// Status filter and the create action are [WorkingLocationTransfersListScreen],
/// shared with Employee Working Location Transfer Management; this supplies the
/// self-service provider, routes and the create call (which needs no employee: a
/// transfer is always the signed-in employee's own). The self-service endpoint
/// can't search, so the list has no search field.
class MyWorkingLocationTransferRequestsScreen extends StatelessWidget {
  const MyWorkingLocationTransferRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyWorkingLocationTransfersProvider>();
    final repository = context.read<MyWorkingLocationTransferRepository>();
    return WorkingLocationTransfersListScreen(
      provider: provider,
      title: 'My Working Location Transfers',
      filtersTooltip: 'Transfer Filters',
      emptyMessage:
          'You have not requested any working location transfers yet.',
      currentRoute: AppRoutes.myWorkingLocationTransferRequests,
      detailsRoute: AppRoutes.myWorkingLocationTransferRequestDetails,
      permissionFeature: PermissionFeature.myWorkingLocationTransferRequests,
      canCreateNow: provider.formCompanyId != null,
      detailsBuilder: (_, id) =>
          MyWorkingLocationTransferRequestDetailsScreen(transferId: id),
      createModalBuilder: (_, save) => WorkingLocationTransferFormModal(
        locationSource: repository,
        onSave: save,
        companyId: provider.formCompanyId,
      ),
      createTransfer: provider.createTransfer,
    );
  }
}
