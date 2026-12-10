import 'package:material_ui/material_ui.dart';

import '../../providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import 'utils/requisition_list_view.dart';

/// Approved Requisitions (`approved-requisitions`): what is ready to be bought,
/// filtered by whether it has been raised for a purchase order.
class ApprovedRequisitionListScreen extends StatelessWidget {
  const ApprovedRequisitionListScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const RequisitionListView<ApprovedRequisitionListProvider>();
}
