import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/offboardingProviders/offboarding_policies_provider.dart';
import '../../providers/offboardingProviders/offboarding_policy_details_provider.dart';
import 'offboarding_policy_details_screen.dart';

/// Details page for one Resignation Policy: [OffboardingPolicyDetailsScreen] over
/// the resignation providers.
class ResignationPolicyDetailsScreen extends StatelessWidget {
  final int policyId;

  const ResignationPolicyDetailsScreen({super.key, required this.policyId});

  @override
  Widget build(BuildContext context) {
    return OffboardingPolicyDetailsScreen(
      provider: context.watch<ResignationPolicyDetailsProvider>(),
      policyId: policyId,
      title: 'Resignation Policy',
      recordName: 'Resignation',
      refreshList: context
          .read<ResignationPoliciesProvider>()
          .refreshAfterChange,
    );
  }
}
