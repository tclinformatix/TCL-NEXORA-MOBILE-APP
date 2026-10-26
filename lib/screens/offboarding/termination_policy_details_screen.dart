import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/offboardingProviders/offboarding_policies_provider.dart';
import '../../providers/offboardingProviders/offboarding_policy_details_provider.dart';
import 'offboarding_policy_details_screen.dart';

/// Details page for one Termination Policy: [OffboardingPolicyDetailsScreen] over
/// the termination providers.
class TerminationPolicyDetailsScreen extends StatelessWidget {
  final int policyId;

  const TerminationPolicyDetailsScreen({super.key, required this.policyId});

  @override
  Widget build(BuildContext context) {
    return OffboardingPolicyDetailsScreen(
      provider: context.watch<TerminationPolicyDetailsProvider>(),
      policyId: policyId,
      title: 'Termination Policy',
      recordName: 'Termination',
      refreshList: context
          .read<TerminationPoliciesProvider>()
          .refreshAfterChange,
    );
  }
}
