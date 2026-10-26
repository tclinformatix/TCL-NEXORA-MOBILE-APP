import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/offboardingProviders/offboarding_policies_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'offboarding_policies_screen.dart';

/// Resignation Policy: a company's named notice periods that resignations are
/// filed under. The list is [OffboardingPoliciesScreen], shared with Termination
/// Policy; this supplies the resignation provider, routes and endpoints.
class ResignationPolicyScreen extends StatelessWidget {
  const ResignationPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return OffboardingPoliciesScreen(
      provider: context.watch<ResignationPoliciesProvider>(),
      title: 'Resignation Policy',
      recordName: 'Resignation',
      currentRoute: AppRoutes.resignationPolicy,
      detailsRoute: AppRoutes.resignationPolicyDetails,
      permissionFeature: PermissionFeature.resignationPolicy,
      modelHistoryEndpoint: ApiEndpoints.resignationPolicyModelHistory,
    );
  }
}
