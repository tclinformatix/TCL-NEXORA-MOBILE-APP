import '../../utils/permission_registry.dart';
import 'requisition_list_provider.dart';

/// Approved Requisitions: the requisition list limited to approved ones, with
/// its own permission and its own filter state.
class ApprovedRequisitionListProvider extends RequisitionListProvider {
  ApprovedRequisitionListProvider({required super.repository});

  @override
  String get viewFeature => PermissionFeature.approvedRequisitions;

  @override
  String? get fixedStatus => 'APPROVED';
}
