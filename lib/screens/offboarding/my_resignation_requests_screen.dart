import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/offboardingProviders/my_resignations_provider.dart';
import '../../repositories/offboardingRepositories/my_resignation_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/permission_registry.dart';
import 'modals/resignation_form_modal.dart';
import 'my_resignation_request_details_screen.dart';
import 'resignations_list_screen.dart';

/// The signed-in employee's resignation requests. The list, its Status filter and
/// the create action are [ResignationsListScreen], shared with Employee
/// Resignation Management; this supplies the self-service provider, routes and
/// the create call (which needs no employee: a resignation is always the
/// signed-in employee's own). The self-service endpoint can't search, so the list
/// has no search field.
class MyResignationRequestsScreen extends StatelessWidget {
  const MyResignationRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyResignationsProvider>();
    final repository = context.read<MyResignationRepository>();
    return ResignationsListScreen(
      provider: provider,
      title: 'My Resignation Requests',
      filtersTooltip: 'Resignation Filters',
      emptyMessage: 'You have not filed any resignation requests yet.',
      currentRoute: AppRoutes.myResignationRequests,
      detailsRoute: AppRoutes.myResignationRequestDetails,
      permissionFeature: PermissionFeature.myResignationRequests,
      canCreateNow: provider.formCompanyId != null,
      detailsBuilder: (_, id) =>
          MyResignationRequestDetailsScreen(resignationId: id),
      createModalBuilder: (_, save) => ResignationFormModal(
        onSave: save,
        policySource: repository,
        reasons: provider.reasons,
        companyId: provider.formCompanyId,
      ),
      createResignation: provider.createResignation,
    );
  }
}
