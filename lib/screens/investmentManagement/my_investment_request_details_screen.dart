import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/investmentManagementProviders/my_investment_details_provider.dart';
import '../../providers/investmentManagementProviders/my_investments_provider.dart';
import 'investment_details_screen.dart';

/// Details page for one of the signed-in employee's investment declarations. The
/// page itself is [InvestmentDetailsScreen], shared with Employee Investment
/// Management; the self-service feature adds nothing to it and only supplies its
/// providers. The requester only watches the Signatories tab.
class MyInvestmentRequestDetailsScreen extends StatelessWidget {
  final int investmentId;

  const MyInvestmentRequestDetailsScreen({
    super.key,
    required this.investmentId,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyInvestmentDetailsProvider>();
    final listProvider = context.read<MyInvestmentsProvider>();
    return InvestmentDetailsScreen(
      provider: provider,
      investmentId: investmentId,
      refreshList: listProvider.refreshAfterChange,
    );
  }
}
