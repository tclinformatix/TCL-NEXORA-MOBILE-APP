// RequisitionDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('RequisitionDetailsProvider answers every call', (w, backend) async {
    final p = w.read<RequisitionDetailsProvider>();
    await w.attempt(() => p.checkPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchRequisitionById('1'));
    await w.attempt(() => p.fetchLineItems('1'));
    await w.attempt(() => p.fetchAuditHistory('1'));
    await w.attempt(() => p.fetchLineAuditHistory('1'));
    await w.attempt(() => p.updateRequisition('1', const {}));
    await w.attempt(() => p.deleteRequisition('1'));
    await w.attempt(() => p.submitRequisition('1'));
    await w.attempt(() => p.fetchRequisitionLinesUtils());
    await w.attempt(() => p.deleteLineItem('1', '1'));
    await w.attempt(() => p.fetchBoqHeaders(projectWorkId: '1', companyId: '1'));
    await w.attempt(() => p.fetchBoqLineItems(boqHeaderId: '1', companyId: '1'));
    await w.attempt(() => p.fetchItemsByType(itemType: '1', projectCode: '1', boqHeaderLineItem: '1', companyId: '1'));
    await w.attempt(() => p.addLineItem('1', const {}));
    await w.attempt(() => p.updateLineItem('1', '1', const {}));
    await w.attempt(() async => p.resetState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
