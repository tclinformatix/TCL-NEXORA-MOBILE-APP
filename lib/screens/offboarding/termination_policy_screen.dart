import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/offboardingProviders/offboarding_policies_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'offboarding_policies_screen.dart';

/// Termination Policy: a company's named notice periods that terminations are
/// filed under. The list is [OffboardingPoliciesScreen], shared with Resignation
/// Policy; this supplies the termination provider, routes and endpoints.
class TerminationPolicyScreen extends StatelessWidget {
  const TerminationPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return OffboardingPoliciesScreen(
      provider: context.watch<TerminationPoliciesProvider>(),
      title: 'Termination Policy',
      recordName: 'Termination',
      currentRoute: AppRoutes.terminationPolicy,
      detailsRoute: AppRoutes.terminationPolicyDetails,
      permissionFeature: PermissionFeature.terminationPolicy,
      modelHistoryEndpoint: ApiEndpoints.terminationPolicyModelHistory,
    );
  }
}
