// The requisition pages' providers, through the app's own repositories, on
// sample data and on a failing server: every public call, in the order the
// page makes them.
import 'package:nexora/providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/daily_site_requisition_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_details_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_form_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_item_history_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_line_form_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/services/download_manager.dart';

import '../../helpers/provider_world.dart';

Future<void> _list(ProviderWorld w, RequisitionListProvider p) async {
  await w.attempt(
    () => p.checkActionPermissions(forceRefresh: true, context: w.context),
  );
  await w.attempt(() => p.fetchUtils(force: true));
  await w.attempt(() => p.searchProjects('a'));
  await w.attempt(p.loadMoreProjects);
  await w.attempt(() => p.searchEmployees('a'));
  await w.attempt(p.loadMoreEmployees);
  await w.attempt(() => p.selectProject('P1'));
  await w.attempt(() => p.selectStatus('DRAFT'));
  await w.attempt(() => p.selectPriority('HIGH'));
  await w.attempt(() => p.selectCreatedBy('e-1'));
  await w.attempt(() => p.selectRaisedForPo(true));
  await w.attempt(() => p.selectDateFrom('2026-12-01'));
  await w.attempt(() => p.selectDateTo('2026-12-31'));
  await w.attempt(() => p.selectApprovalDateFrom('2026-12-01'));
  await w.attempt(() => p.selectApprovalDateTo('2026-12-31'));
  await w.attempt(p.resetFilters);
  await w.attempt(() => p.handleSearch('a'));
  await w.attempt(p.goToFirstPage);
  await w.attempt(p.goToPreviousPage);
  await w.attempt(p.goToNextPage);
  await w.attempt(p.goToLastPage);
  await w.attempt(() => p.jumpToPage(2));
  await w.attempt(() => p.changePageSize(50));
  await w.attempt(p.fetchRequisitions);
  await w.attempt(() => p.createRequisition(const {}));
  await w.attempt(() => p.deleteRequisition('1'));
  await w.attempt(() => p.raiseForPo('1', 'Urgent'));
  await w.attempt(() => p.fetchHistory('1'));
  p.restoreNavigationState(p.captureNavigationState() ?? const {});
  p.resetDataAndState();
}

void main() {
  providerTest('requisition list answers every call', (w, backend) async {
    await _list(w, w.read<RequisitionListProvider>());
  });

  providerTest('approved requisitions answer every call', (w, backend) async {
    await _list(w, w.read<ApprovedRequisitionListProvider>());
  });

  providerTest('requisition record answers every call', (w, backend) async {
    final p = RequisitionDetailsProvider(
      repository: w.read<RequisitionRepository>(),
      downloadManager: w.read<DownloadManager>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    p.searchLines('a');
    p.startSelectingAll();
    p.toggleSelectAllLines();
    await w.attempt(() => p.adjustQuantities(const {'1': 1}, 'Stock'));
    await w.attempt(() => p.raiseSelectedForPo('Urgent'));
    await w.attempt(() => p.addSelectedToSummary('MATERIAL'));
    await w.attempt(p.refreshAfterDecision);
    await w.attempt(p.fetchHistory);
    await w.attempt(() => p.fetchLineHistory('1'));
    p.dispose();
  });

  providerTest('requisition forms answer every call', (w, backend) async {
    final form = RequisitionFormProvider(
      repository: w.read<RequisitionRepository>(),
      companyId: 'c-1',
    );
    await w.attempt(form.load);
    await w.attempt(() => form.selectProject('P1'));
    form.dispose();

    final line = RequisitionLineFormProvider(
      repository: w.read<RequisitionRepository>(),
      companyId: 'c-1',
      projectCode: 'P1',
    );
    await w.attempt(line.load);
    await w.attempt(() => line.selectItemType('GENERAL'));
    await w.attempt(() => line.selectProjectWork('1'));
    await w.attempt(() => line.selectBoqHeader('1'));
    await w.attempt(() => line.selectBoqLine('1'));
    line.selectItem('1');
    line.selectUnit('1');
    await w.attempt(() => line.searchUnits('a'));
    await w.attempt(line.loadMoreUnits);
    await w.attempt(() => line.searchProjectWorks('a'));
    await w.attempt(line.loadMoreProjectWorks);
    line.dispose();
  });

  providerTest('item history answers every call', (w, backend) async {
    final p = RequisitionItemHistoryProvider(
      repository: w.read<RequisitionRepository>(),
      downloadManager: w.read<DownloadManager>(),
      itemId: '1',
    );
    await w.attempt(p.load);
    await w.attempt(() => p.selectProjectWork('1'));
    await w.attempt(() => p.selectBudgetItem('1'));
    await w.attempt(() => p.goToPage(2));
    await w.attempt(() => p.changePageSize(50));
    p.dispose();
  });

  providerTest('daily site sheet answers every call', (w, backend) async {
    final p = w.read<DailySiteRequisitionProvider>();
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.searchProjects('a'));
    await w.attempt(p.loadMoreProjects);
    await w.attempt(() => p.selectDate('2026-12-01'));
    await w.attempt(() => p.shiftDate(1));
    await w.attempt(() => p.selectProject('P1'));
    await w.attempt(() => p.selectHeaderType('MATERIAL'));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetchSheet);
    p.toggleSelectAll();
    await w.attempt(() => p.addLine(const {}));
    await w.attempt(() => p.updateLine('1', const {}));
    await w.attempt(() => p.deleteLine('1'));
    await w.attempt(p.deleteSelected);
    await w.attempt(() => p.fetchHistory('1'));
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.resetDataAndState();
  });

  providerTest('summarizer answers every call', (w, backend) async {
    final p = w.read<RequisitionSummarizerProvider>();
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(() => p.fetchCompany(force: true));
    await w.attempt(() => p.selectDate('2026-12-01'));
    await w.attempt(() => p.shiftDate(1));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(p.fetchSheet);
    await w.attempt(p.generate);
    p.stopPolling();
    await w.attempt(p.checkRun);
    p.pausePolling();
    await w.attempt(p.resumePolling);
    await w.attempt(() => p.updateRow('1', const {}));
    await w.attempt(p.fetchAnalytics);
    await w.attempt(() => p.fetchHistory('1'));
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.stopPolling();
    p.resetDataAndState();
  });
}
