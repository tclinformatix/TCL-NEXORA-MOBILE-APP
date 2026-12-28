import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/requisitionManagement/requisition_models.dart';
import '../../providers/requisitionManagementProviders/requisition_details_provider.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/download_manager.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import '../../widgets/general/collapsing_tabs_view.dart';
import 'details/requisition_details_common.dart';
import 'details/requisition_lines_tab.dart';
import 'details/requisition_linked_tabs.dart';
import 'details/requisition_overview_tab.dart';
import 'modals/requisition_action_modals.dart';
import 'utils/requisition_widgets.dart';

/// One requisition: an overview, its line items, and the purchase orders,
/// material issues and stock transfers raised against it.
class RequisitionDetailsScreen extends StatelessWidget {
  final String requisitionId;

  const RequisitionDetailsScreen({super.key, required this.requisitionId});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => RequisitionDetailsProvider(
      repository: context.read<RequisitionRepository>(),
      downloadManager: context.read<DownloadManager>(),
      id: requisitionId,
    ),
    child: const _RequisitionDetailsView(),
  );
}

class _RequisitionDetailsView extends StatefulWidget {
  const _RequisitionDetailsView();

  @override
  State<_RequisitionDetailsView> createState() =>
      _RequisitionDetailsViewState();
}

class _RequisitionDetailsViewState extends State<_RequisitionDetailsView>
    with SingleTickerProviderStateMixin {
  static const _linesTab = 1;

  late final TabController _tabs;

  late final RequisitionDetailsProvider _provider = context
      .read<RequisitionDetailsProvider>();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.hasViewPermission) return;
    await _provider.load();
  }

  void _raiseForPo() {
    _provider.startSelectingAll();
    _tabs.animateTo(_linesTab);
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  void _openSignatories(RequisitionDetail details) => showSignatoryModal(
    context,
    SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.requisition,
      taskObjectId: details.id,
      title: 'Requisition Signatories',
      signatories: details.signatoryDetails,
      history: details.signatoryHistory,
      refreshData: () => applyToRequisition(context, () async {
        await _provider.refreshAfterDecision();
        return true;
      }),
    ),
  );

  void _openAdjustmentHistory() => showRequisitionSheet<void>(
    context,
    QuantityAdjustmentHistoryModal(
      fetch: () => _provider.repository.fetchQuantityAdjustments(_provider.id),
    ),
  );

  List<Widget> _appBarActions(
    RequisitionDetailsProvider provider,
    RequisitionDetail details,
  ) => buildDetailsAppBarActions(
    // Whether the viewer may decide is the server's call, never a permission's.
    signatories: details.signatoryDetails.isEmpty
        ? null
        : DetailsBarAction(
            label: 'Signatories',
            icon: Icons.groups_rounded,
            onPressed: () => _openSignatories(details),
          ),
    actions: [
      if (details.quantityAdjustmentCount > 0)
        DetailsBarAction(
          label: 'Quantity Adjustments',
          icon: Icons.tune_rounded,
          onPressed: _openAdjustmentHistory,
        ),
      if (provider.hasExportPermission)
        DetailsBarAction(
          label: 'Export',
          icon: Icons.file_download_outlined,
          loading: provider.isExporting,
          menu: [
            DetailsBarMenuEntry(
              label: 'Export PDF',
              icon: Icons.picture_as_pdf_outlined,
              onSelected: () => provider.export(excel: false),
            ),
            DetailsBarMenuEntry(
              label: 'Export Excel',
              icon: Icons.table_chart_outlined,
              onSelected: () => provider.export(excel: true),
            ),
          ],
        ),
    ],
  );

  /// The page before there is a record to put in tabs.
  Widget _plain(Widget body) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: _back,
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
      ),
      title: const Text('Requisition Details'),
    ),
    body: SafeArea(child: body),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    final details = provider.details;
    const skeleton = GenericSkeletonLoader(itemCount: 5, itemHeight: 130);
    final checking =
        provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading;

    // A refresh re-checks permissions; keep a shown record on screen.
    if (checking && details == null) return _plain(skeleton);
    if (!checking && !provider.hasViewPermission) {
      return _plain(
        Center(
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.requisitionList,
              PermissionAction.view,
            ),
          ),
        ),
      );
    }
    if (details == null) {
      if (provider.detailsStatus != DataUiStatus.error) return _plain(skeleton);
      return _plain(
        Center(
          child: RequisitionMessage(
            icon: Icons.error_outline_rounded,
            text: provider.detailsError ?? 'Failed to load the requisition',
            onRetry: provider.load,
          ),
        ),
      );
    }

    return PopScope(
      // Back leaves ticking lines before it leaves the page.
      canPop: !provider.isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) provider.exitSelectionMode();
      },
      child: Scaffold(
        body: SafeArea(
          top: false,
          child: CollapsingTabsView(
            leading: IconButton(
              tooltip: 'Back',
              onPressed: _back,
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            title: 'Requisition Details',
            subtitle: details.requisitionNo,
            actions: _appBarActions(provider, details),
            controller: _tabs,
            tabs: const [
              TabHeader(title: 'Overview', icon: Icons.dashboard_outlined),
              TabHeader(title: 'Line Items', icon: Icons.list_alt_rounded),
              TabHeader(
                title: 'Purchase Orders',
                icon: Icons.receipt_long_outlined,
              ),
              TabHeader(title: 'Material Issues', icon: Icons.outbox_outlined),
              TabHeader(
                title: 'Stock Transfers',
                icon: Icons.local_shipping_outlined,
              ),
            ],
            children: [
              RequisitionOverviewTab(
                onRefresh: _refresh,
                onRaiseForPo: _raiseForPo,
              ),
              RequisitionLinesTab(onRefresh: _refresh),
              RequisitionPurchaseOrdersTab(onRefresh: _refresh),
              RequisitionMaterialIssuesTab(onRefresh: _refresh),
              RequisitionStockTransfersTab(onRefresh: _refresh),
            ],
          ),
        ),
      ),
    );
  }
}
