import 'package:material_ui/material_ui.dart';

import '../../providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'utils/requisition_list_view.dart';

/// Requisition List (`requisition-list`): every requisition of a company, with
/// search, filters and analytics; creating one opens its page to add items.
class RequisitionListScreen extends StatelessWidget {
  const RequisitionListScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const RequisitionListView<RequisitionListProvider>();
}
