import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/employeeProviders/my_working_location_transfers_provider.dart';
import '../../providers/employeeProviders/working_location_transfer_details_providers.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import 'working_location_transfer_details_screen.dart';

/// Details page for one of the signed-in employee's working location transfer
/// requests. The page itself is [WorkingLocationTransferDetailsScreen], shared
/// with Employee Working Location Transfer Management; the self-service router
/// has no audit history, so there is nothing more, and the signatory chain is only
/// followed, never decided.
class MyWorkingLocationTransferRequestDetailsScreen extends StatelessWidget {
  final int transferId;

  const MyWorkingLocationTransferRequestDetailsScreen({
    super.key,
    required this.transferId,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyWorkingLocationTransferDetailsProvider>();
    // The employee's own list knows their company; with it unloaded the details
    // page falls back to asking for it when the edit form opens.
    final companyId = context
        .read<MyWorkingLocationTransfersProvider>()
        .formCompanyId;
    return WorkingLocationTransferDetailsScreen(
      provider: provider,
      transferId: transferId,
      companyId: companyId,
      refreshList: context
          .read<MyWorkingLocationTransfersProvider>()
          .refreshAfterChange,
      locationSource: context.read<MyWorkingLocationTransferRepository>(),
    );
  }
}
