import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/requisitionManagement/summarizer_models.dart';
import '../../providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'details/requisition_details_common.dart';
import 'modals/sheet_export_modal.dart';
import 'modals/summarizer_insights_modal.dart';
import 'modals/top_sheet_edit_modal.dart';
import 'utils/requisition_day_bar.dart';
import 'utils/requisition_widgets.dart';
import 'utils/summarizer_widgets.dart';

/// Requisition Summarizer (`requisition-summarizer`): the day's top sheet, one
/// written summary per project with what it asked for, paid and still owes.
class RequisitionSummarizerScreen extends StatefulWidget {
  const RequisitionSummarizerScreen({super.key});

  @override
  State<RequisitionSummarizerScreen> createState() =>
      _RequisitionSummarizerScreenState();
}

class _RequisitionSummarizerScreenState
    extends State<RequisitionSummarizerScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  Timer? _searchDebounce;
  late final RequisitionSummarizerProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = context.read<RequisitionSummarizerProvider>();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // A link from a day's site requisitions names the day.
      final day = ModalRoute.of(context)?.settings.arguments;
      _provider.resetDataAndState();
      final restored = AppNavigation.bindRestorable(context, _provider);
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _search.text = restored['search'] as String? ?? '';
        setState(() {});
      } else if (day is String) {
        _provider.openOn(day);
      }
      await _load();
    });
  }

  Future<void> _load({bool force = false}) async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canOpenPage || !_provider.hasViewPermission) {
      return;
    }
    await _provider.fetchCompany(force: force);
    if (!mounted) return;
    await Future.wait([_provider.fetchSheet(), _provider.checkRun()]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _provider.resumePolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _provider.pausePolling();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _provider.stopPolling();
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) _provider.handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _search.clear();
    _searchDebounce?.cancel();
    setState(() {});
    _provider.handleSearch('');
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openInsights() => showRequisitionSheet<void>(
    context,
    SummarizerInsightsModal(provider: _provider),
  );

  void _openDailySite() => AppNavigation.switchTo(
    AppRoutes.dailySiteRequisitions,
    args: _provider.date,
  );

  Future<void> _edit(TopSheetRow row) => showRequisitionSheet<void>(
    context,
    TopSheetEditModal(
      row: row,
      onSave: (data) => _provider.updateRow(row.id, data),
    ),
  );

  /// A summary written by hand is only replaced once the user agrees.
  Future<void> _regenerate(TopSheetRow row) async {
    if (row.isManual) {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (context) => ActionConfirmationDialog(
          icon: Icons.auto_awesome_rounded,
          primaryColor: Colors.orange,
          title: 'Regenerate Summary',
          subtitle:
              'The summary for ${row.projectName} was edited by hand. '
              'Regenerating replaces it with a new one; the edited text stays '
              "in the row's history.",
          isIrreversible: false,
          confirmLabel: 'Regenerate',
          confirmIcon: Icons.auto_awesome_rounded,
          onConfirm: () => Navigator.pop(context, true),
        ),
      );
      if (confirmed != true) return;
    }
    await _provider.generate(row: row);
  }

  Future<void> _export() async {
    final format = await SheetExportModal.show(
      context,
      title: 'Export Top Sheet',
      scope: '${requisitionDate(_provider.day)} · All Projects',
    );
    if (format != null) await _provider.export(format);
  }

  void _openHistory(TopSheetRow row) {
    final provider = _provider;
    showRequisitionSheet<void>(
      context,
      ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistory(row.id),
          title: 'Summary History',
          moduleHeaderWidget: requisitionHistoryHeader(
            context,
            row.projectName,
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  void _openModelHistory() {
    showRequisitionSheet<void>(
      context,
      const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.topSheetModelHistory,
        fallbackModelName: 'Top Sheet Summary',
        backend: BackendSource.erp,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionSummarizerProvider>();
    final ready =
        provider.canOpenPage &&
        provider.hasViewPermission &&
        provider.companyStatus == DataUiStatus.loaded;

    return AppShell(
      currentRoute: AppRoutes.requisitionSummarizer,
      floatingActionButton: !ready || provider.isBusy
          ? null
          : _buildFab(provider),
      child: RefreshIndicator(
        onRefresh: () => _load(force: true),
        child: CustomScrollView(
          key: const PageStorageKey('requisition_summarizer'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Requisition Summarizer',
              subtitle: provider.company?.companyName,
              actions: !ready
                  ? null
                  : [
                      IconButton(
                        tooltip: 'Summarizer Insights',
                        onPressed: _openInsights,
                        icon: const Icon(Icons.insights_rounded),
                      ),
                      if (provider.canOpenDailySite)
                        IconButton(
                          tooltip: 'Daily Site Requisitions',
                          onPressed: _openDailySite,
                          icon: const Icon(Icons.apartment_rounded),
                        ),
                    ],
              appBarBottomWidget: !ready
                  ? null
                  : PreferredSize(
                      preferredSize: const Size.fromHeight(116),
                      child: _toolbar(provider),
                    ),
            ),
            if (provider.isExporting)
              const SliverToBoxAdapter(child: LinearProgressIndicator()),
            ..._buildBody(provider),
          ],
        ),
      ),
    );
  }

  /// The day and the search.
  Widget _toolbar(RequisitionSummarizerProvider provider) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      RequisitionDayBar(
        day: provider.day,
        isToday: provider.isToday,
        onShift: provider.shiftDate,
        onPick: (day) => provider.selectDate(requisitionApiDate(day)),
        onToday: () => provider.selectDate(provider.today),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: CustomTextFormField(
          controller: _search,
          hint: 'Search summaries, remarks, project...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffix: _search.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded),
                )
              : null,
          onChanged: (v) => _onSearchChanged(v ?? ''),
          maxLines: 1,
        ),
      ),
    ],
  );

  List<Widget> _buildBody(RequisitionSummarizerProvider provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 4, itemHeight: 160),
    );
    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;
    Widget failed(String? message, VoidCallback retry) =>
        requisitionMessageSliver(
          RequisitionMessage(
            icon: Icons.error_outline_rounded,
            text: message ?? 'Something went wrong',
            onRetry: retry,
          ),
        );
    Widget refused(String feature) => SliverFillRemaining(
      hasScrollBody: false,
      child: NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          feature,
          PermissionAction.view,
        ),
      ),
    );

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!provider.canOpenPage) {
      return [refused(PermissionFeature.requisitionSummarizer)];
    }
    if (!provider.hasViewPermission) {
      return [refused(PermissionFeature.topSheet)];
    }
    if (waiting(provider.companyStatus)) return const [skeleton];
    if (provider.companyStatus == DataUiStatus.error) {
      return [failed(provider.companyError, () => _load(force: true))];
    }

    final job = provider.job;
    return [
      if (job != null && job.isRunning)
        SliverToBoxAdapter(child: SummarizeProgressCard(job: job)),
      ...switch (provider.status) {
        DataUiStatus.initial || DataUiStatus.loading => const [skeleton],
        DataUiStatus.error => [failed(provider.error, provider.fetchSheet)],
        DataUiStatus.empty => [
          // While a run is writing the first rows, its progress says enough.
          if (!provider.isRunning) _empty(provider),
        ],
        _ => [_sheet(provider)],
      },
    ];
  }

  Widget _empty(RequisitionSummarizerProvider provider) {
    final day = requisitionDate(provider.day);
    final waiting = provider.sheet.unsummarizedCount;

    final RequisitionMessage message;
    if (provider.search != null) {
      message = const RequisitionMessage(
        icon: Icons.search_off_rounded,
        text: 'No summaries match your search.',
      );
    } else if (waiting > 0) {
      message = RequisitionMessage(
        icon: Icons.auto_awesome_rounded,
        text:
            '$waiting project${waiting == 1 ? ' has' : 's have'} site '
            'requisitions on $day waiting to be summarized.',
        action: !provider.hasGeneratePermission
            ? null
            : ElevatedButton.icon(
                onPressed: provider.isStarting ? null : provider.generate,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Generate Summaries'),
              ),
      );
    } else {
      message = RequisitionMessage(
        icon: Icons.summarize_rounded,
        text: 'There are no site requisitions on $day yet.',
        action: !provider.canOpenDailySite
            ? null
            : ElevatedButton.icon(
                onPressed: _openDailySite,
                icon: const Icon(Icons.apartment_rounded),
                label: const Text('Open Daily Site Requisitions'),
              ),
      );
    }
    return requisitionMessageSliver(message);
  }

  Widget _sheet(RequisitionSummarizerProvider provider) {
    final rows = provider.sheet.rows;
    return SliverPadding(
      padding: const EdgeInsets.only(top: 4, bottom: 88),
      sliver: SliverList.builder(
        itemCount: rows.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return TopSheetTotalsCard(sheet: provider.sheet);
          final row = rows[index - 1];
          return TopSheetCard(
            key: ValueKey(row.id),
            row: row,
            menu: _rowMenu(provider, row),
          );
        },
      ),
    );
  }

  Widget? _rowMenu(RequisitionSummarizerProvider provider, TopSheetRow row) {
    final actions = <(IconData, String, VoidCallback)>[
      if (provider.hasUpdatePermission)
        (Icons.edit_rounded, 'Edit', () => _edit(row)),
      if (provider.hasGeneratePermission &&
          !provider.isRunning &&
          !provider.isStarting)
        (
          Icons.auto_awesome_rounded,
          'Regenerate Summary',
          () => _regenerate(row),
        ),
      if (provider.hasAuditViewPermission)
        (Icons.history_rounded, 'View History', () => _openHistory(row)),
    ];
    if (actions.isEmpty) return null;

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Summary actions',
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final (icon, label, action) in actions)
          PopupMenuItem(
            value: action,
            child: Row(
              spacing: 12,
              children: [Icon(icon, size: 20), Text(label)],
            ),
          ),
      ],
    );
  }

  Widget? _buildFab(RequisitionSummarizerProvider provider) {
    final hasRows = provider.sheet.rows.isNotEmpty;
    final idle = !provider.isRunning && !provider.isStarting;
    final canGenerate = provider.hasGeneratePermission && idle;

    return requisitionFab([
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View All Summary History',
          onPressed: _openModelHistory,
        ),
      if (provider.hasExportPermission &&
          hasRows &&
          !provider.isRunning &&
          !provider.isExporting)
        (
          icon: Icons.download_rounded,
          color: Colors.teal,
          tooltip: 'Export Top Sheet',
          onPressed: _export,
        ),
      if (canGenerate && hasRows)
        (
          icon: Icons.restart_alt_rounded,
          color: Colors.indigo,
          tooltip: 'Rewrite Every Summary',
          onPressed: () => provider.generate(rewriteAll: true),
        ),
      if (canGenerate && (hasRows || provider.sheet.unsummarizedCount > 0))
        (
          icon: Icons.auto_awesome_rounded,
          color: AppTheme.primaryColor,
          tooltip: hasRows ? 'Update Changed Summaries' : 'Generate Summaries',
          onPressed: provider.generate,
        ),
    ]);
  }
}
