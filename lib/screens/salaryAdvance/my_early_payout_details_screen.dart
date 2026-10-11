import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/salaryAdvanceProviders/my_early_payout_details_provider.dart';
import '../../providers/salaryAdvanceProviders/my_early_payouts_provider.dart';
import 'early_payout_details_screen.dart';

/// Details page for one of the signed-in employee's early payout requests. The
/// page itself is [EarlyPayoutDetailsScreen], shared with Employee Early
/// Payouts; the self-service feature adds nothing to it and only supplies its
/// providers. The requester only watches the Signatories tab.
class MyEarlyPayoutDetailsScreen extends StatelessWidget {
  final int requestId;

  const MyEarlyPayoutDetailsScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyEarlyPayoutDetailsProvider>();
    final listProvider = context.read<MyEarlyPayoutsProvider>();
    return EarlyPayoutDetailsScreen(
      provider: provider,
      requestId: requestId,
      refreshList: listProvider.refreshAfterChange,
    );
  }
}
