import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/offboardingProviders/my_resignation_details_provider.dart';
import '../../providers/offboardingProviders/my_resignations_provider.dart';
import '../../repositories/offboardingRepositories/my_resignation_repository.dart';
import 'resignation_details_screen.dart';

/// Details page for one of the signed-in employee's resignation requests. The page
/// itself is [ResignationDetailsScreen], shared with Employee Resignation
/// Management; the self-service router has no audit history, so there is nothing
/// more, and the signatory chain is only followed, never decided.
class MyResignationRequestDetailsScreen extends StatelessWidget {
  final int resignationId;

  const MyResignationRequestDetailsScreen({
    super.key,
    required this.resignationId,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyResignationDetailsProvider>();
    return ResignationDetailsScreen(
      provider: provider,
      resignationId: resignationId,
      refreshList: context.read<MyResignationsProvider>().refreshAfterChange,
      policySource: context.read<MyResignationRepository>(),
    );
  }
}
