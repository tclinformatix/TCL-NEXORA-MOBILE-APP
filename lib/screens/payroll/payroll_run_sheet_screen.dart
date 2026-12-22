import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/payroll/payroll_run_records_models.dart';
import '../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../providers/payrollProviders/payroll_run_provider.dart'
    show PayrollRunPermissions;
import '../../providers/payrollProviders/payroll_run_records_provider.dart';
import '../../repositories/employeeRepositories/employee_bulk_repository.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../utils/common_primitives.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../employees/modals/employee_bulk_modals.dart';
import 'modals/payroll_run_export_modal.dart';
import 'modals/payroll_run_sheet_modals.dart';
import 'modals/payroll_run_simulation_result.dart';
import 'payroll_disbursement_handoff.dart';
import 'utils/payroll_disbursement_widgets.dart';
import 'utils/payroll_sheet_breakdown_panel.dart';
import 'utils/payroll_sheet_grid.dart';

/// Pinning a data column is offered above this width, as the web does.
const double kPayrollSheetPinningWidth = 900;

enum _SheetMenu {
  columns,
  resetZoom,
  addEmployees,
  bulkUpdate,
  uploadHistory,
  exportPdf,
  exportExcel,
  disbursement,
}

/// A run's **Payroll Spreadsheet View**: every employee's record as a sheet.
///
/// The app bar carries undo and redo, with Columns, Add Employees, Bulk
/// Update, Upload History, Export and Disbursement in its menu and the search
/// as its bottom; it slides away as the sheet is scrolled up and back on the
/// way down. The breakdown sits in a bar at the bottom that pulls up.
///
/// It needs the route's [PayrollRunDetailsProvider] (the run's status and
/// locations, and what the user may do), which the Records page hands over.
class PayrollRunSheetScreen extends StatelessWidget {
  final int runId;

  const PayrollRunSheetScreen({super.key, required this.runId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PayrollRunSheetProvider(
        repository: context.read<PayrollRunRepository>(),
        runId: runId,
      )..load(),
      child: const _PayrollRunSheetView(),
    );
  }
}

class _PayrollRunSheetView extends StatefulWidget {
  const _PayrollRunSheetView();

  @override
  State<_PayrollRunSheetView> createState() => _PayrollRunSheetViewState();
}

class _PayrollRunSheetViewState extends State<_PayrollRunSheetView> {
  final TextEditingController _search = TextEditingController();
  final GlobalKey<PayrollSheetGridState> _gridKey = GlobalKey();
  Timer? _debounce;
  late final PayrollRunDetailsProvider _details;
  bool _wasCalculating = false;

  PayrollRunSheetProvider get _sheet => context.read<PayrollRunSheetProvider>();

  @override
  void initState() {
    super.initState();
    _details = context.read<PayrollRunDetailsProvider>();
    _wasCalculating = _details.details?.isCalculating ?? false;
    _details.addListener(_onDetails);
    // The group filter needs the run's company; the Records page has loaded it.
    final companyId = _details.details?.companyId;
    if (companyId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sheet.loadPayrollGroups(companyId);
      });
    }
  }

  @override
  void dispose() {
    _details.removeListener(_onDetails);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// The run's status polls while it calculates; when it settles the records
  /// it wrote are the ones to show.
  void _onDetails() {
    final calculating = _details.details?.isCalculating ?? false;
    if (_wasCalculating && !calculating && mounted) {
      _sheet.load(silent: true);
    }
    _wasCalculating = calculating;
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _sheet.search(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _search.clear();
    _debounce?.cancel();
    _sheet.search('');
    setState(() {});
  }

  Future<T?> _sheetModal<T>(Widget child) {
    return showAppSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => child,
    );
  }

  bool _isReadOnly(PayrollRunDetail run, PayrollRunPermissions can) {
    final status = run.statusUpper;
    return run.isCalculating ||
        status == PayrollRunStatus.approved ||
        status == PayrollRunStatus.paid ||
        status == PayrollRunStatus.cancelled ||
        status == 'POSTED' ||
        !can.update;
  }

  // ── Row actions ───────────────────────────────────────────────────────────

  void _lineItems(PayrollSheetRecord row) {
    final sim = row.toSimulation();
    _sheetModal<void>(
      PayrollLineItemsSheet(
        employeeName: row.employeeName,
        items: sim.lineItems,
      ),
    );
  }

  void _outstanding(PayrollSheetRecord row) {
    final sim = row.toSimulation();
    _sheetModal<void>(
      PayrollOutstandingItemsSheet(
        employeeName: row.employeeName,
        items: sim.outstandingItems,
      ),
    );
  }

  void _recalculate(PayrollSheetRecord row) {
    final sheet = _sheet;
    showAppDialog(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.restart_alt_rounded,
        primaryColor: Colors.orange.shade800,
        title: 'Recalculate Record',
        subtitle:
            'Rebuild ${row.employeeName} (${row.employeeId}) from their '
            'current inputs? Manual edits on this record are discarded.',
        isIrreversible: true,
        confirmLabel: 'Recalculate',
        confirmIcon: Icons.restart_alt_rounded,
        onConfirm: () async {
          Navigator.pop(dialogContext);
          final ok = await sheet.recalculate(row);
          if (ok && mounted) unawaited(_details.fetchSyncIssues());
        },
      ),
    );
  }

  void _delete(PayrollSheetRecord row) {
    final sheet = _sheet;
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Payroll Record',
        subtitle:
            'Take this employee out of the payroll run? Their loan, advance '
            'and arrears recoveries on it are reversed.',
        content: Text(
          '${row.employeeName} (${row.employeeId})',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final ok = await sheet.delete(row);
          if (ok && mounted) unawaited(_details.fetchSyncIssues());
        },
      ),
    );
  }

  Future<void> _pickLocation(PayrollSheetRecord row) async {
    final sheet = _sheet;
    final picked = await _sheetModal<PayrollDisbursementLocation>(
      PayrollRunLocationPicker(
        employeeName: row.employeeName,
        currentId: row.payrollLocationId,
        locations: sheet.locations,
      ),
    );
    if (picked != null) sheet.changeLocation(row.id, picked);
  }

  // ── Menu ──────────────────────────────────────────────────────────────────

  void _onMenu(_SheetMenu item, PayrollDetailsContext c) {
    switch (item) {
      case _SheetMenu.columns:
        _sheetModal<void>(
          PayrollRunColumnsModal(provider: _sheet, canPin: c.canPin),
        );
      case _SheetMenu.resetZoom:
        _gridKey.currentState?.resetZoom();
      case _SheetMenu.addEmployees:
        _sheetModal<bool>(
          PayrollRunAddEmployeesModal(
            provider: _sheet,
            locations: c.run.locations,
          ),
        ).then((added) {
          if (added == true && mounted) _details.fetchDetails(silent: true);
        });
      case _SheetMenu.bulkUpdate:
        _openBulk(c, history: false);
      case _SheetMenu.uploadHistory:
        _openBulk(c, history: true);
      case _SheetMenu.exportPdf:
        _export(TaxExportFormat.pdf);
      case _SheetMenu.exportExcel:
        _export(TaxExportFormat.excel);
      case _SheetMenu.disbursement:
        _openDisbursement(c);
    }
  }

  void _openBulk(PayrollDetailsContext c, {required bool history}) {
    final companyId = c.run.companyId;
    if (companyId == null) return;
    final repository = context.read<PayrollRecordBulkRepository>();
    final sheet = _sheet;
    Future<void> refresh() async {
      await sheet.load(silent: true);
      await _details.fetchDetails(silent: true);
      await _details.fetchSyncIssues();
    }

    _sheetModal<void>(
      history
          ? EmployeeBulkHistoryModal(
              companyId: companyId,
              repository: repository,
              title: 'Payroll Records Bulk Upload History',
              onCompleted: (_) => refresh(),
            )
          : EmployeeBulkUploadModal(
              companyId: companyId,
              companyName: c.run.runName,
              repository: repository,
              formats: c.can.bulkFormats,
              params: {'payroll_run_id': '${c.run.id}'},
              title: 'Bulk Update Payroll Records',
              intro: 'Update the records of ',
              rowNoun: 'employee',
              onCompleted: (_) => refresh(),
            ),
    );
  }

  void _export(TaxExportFormat format) {
    unawaited(
      _sheetModal<void>(
        PayrollRunExportModal(provider: _details, format: format),
      ),
    );
  }

  void _openLocationFilter() {
    _sheetModal<void>(PayrollRunLocationFilterModal(provider: _sheet));
  }

  void _openDisbursement(PayrollDetailsContext c) {
    _sheetModal<void>(
      _DisbursementSheet(
        sheet: _sheet,
        onOpen: (withSelection) => openPayrollDisbursementFromSheet(
          runId: c.run.id,
          selection: withSelection ? _sheet.disbursementSelection : const {},
        ),
      ),
    );
  }

  void _openComponents() {
    final records = [for (final r in _sheet.visibleRows) r.toSimulation()];
    _sheetModal<void>(PayrollComponentBreakdownSheet(records: records));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget _state(IconData icon, String title, String message, {Widget? action}) {
    return CustomScrollView(
      slivers: [
        PayrollListMessage(
          icon: icon,
          title: title,
          message: message,
          action: action,
        ),
      ],
    );
  }

  Widget _body(
    PayrollRunSheetProvider sheet,
    PayrollRunDetail run,
    bool pinning,
    double bottomInset,
  ) {
    if (run.isCalculating) {
      return _state(
        Icons.hourglass_top_rounded,
        'Calculation in progress',
        'The payroll is being calculated. The sheet opens when it finishes.',
      );
    }
    if (sheet.rows.isEmpty) {
      switch (sheet.status) {
        case DataUiStatus.error:
          return _state(
            Icons.error_outline_rounded,
            'Could not load the records',
            sheet.error ?? 'Failed to load the payroll records',
            action: OutlinedButton.icon(
              onPressed: sheet.load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          );
        case DataUiStatus.empty:
          return _state(
            Icons.table_rows_outlined,
            'No payroll records',
            'Calculate the run to create its records.',
          );
        default:
          return const GenericSkeletonLoader(itemCount: 8, itemHeight: 44);
      }
    }
    if (sheet.visibleRows.isEmpty) {
      return _state(
        Icons.search_off_rounded,
        'No matching employees',
        'Nothing on this sheet matches "${sheet.query.trim()}".',
      );
    }

    final columns = sheet.visibleColumns(pinning: pinning);
    final pinned = pinning
        ? sheet.pinnedKeys.where((k) => columns.any((c) => c.key == k)).length
        : 0;
    return PayrollSheetGrid(
      key: _gridKey,
      provider: sheet,
      columns: columns,
      rows: sheet.visibleRows,
      pinnedCount: pinned,
      bottomInset: kPayrollBreakdownHandle + 8 + bottomInset,
      actions: PayrollSheetActions(
        onLineItems: _lineItems,
        onOutstanding: _outstanding,
        onRecalculate: _recalculate,
        onDelete: _delete,
        onPickLocation: _pickLocation,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sheet = context.watch<PayrollRunSheetProvider>();
    final details = context.watch<PayrollRunDetailsProvider>();
    final run = details.details;
    if (run == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final can = details.permissions;
    final readOnly = _isReadOnly(run, can);
    sheet.configure(
      isApproved: run.statusUpper == PayrollRunStatus.approved,
      canEditSalary: can.editMonthlySalary,
      readOnly: readOnly,
      locations: run.locations,
    );
    final pinning =
        MediaQuery.sizeOf(context).width > kPayrollSheetPinningWidth;
    final ctx = PayrollDetailsContext(run: run, can: can, canPin: pinning);

    final status = run.statusUpper;
    final canAdd =
        can.update &&
        !run.isCalculating &&
        (status == PayrollRunStatus.draft ||
            status == PayrollRunStatus.calculated);
    final canBulk = can.canBulkUpload;
    final canPdf = can.export && run.canViewPayrollRecords;
    final canExcel = can.excelExport && run.canViewPayrollRecords;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    // Denser than the bar's default, so undo, redo and the menu sit close.
    Widget dense(Widget child) => IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(visualDensity: VisualDensity.compact),
      ),
      child: child,
    );
    final canDisburse =
        run.statusUpper == PayrollRunStatus.approved && can.canPay;

    PopupMenuItem<_SheetMenu> item(
      _SheetMenu value,
      IconData icon,
      String label,
    ) => PopupMenuItem(
      value: value,
      child: Row(spacing: 12, children: [Icon(icon, size: 20), Text(label)]),
    );

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: NestedScrollView(
              floatHeaderSlivers: true,
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                CustomSliverAppBar(
                  floating: true,
                  pinned: false,
                  snap: true,
                  leading: IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  title: 'Payroll Record Sheet',
                  subtitle: sheet.isSavingAny
                      ? 'Saving…'
                      : '${run.runName} | ${sheet.rows.length} employees',
                  actions: [
                    dense(
                      IconButton(
                        tooltip: 'Undo',
                        onPressed: sheet.canUndo ? sheet.undo : null,
                        icon: const Icon(Icons.undo_rounded),
                      ),
                    ),
                    dense(
                      IconButton(
                        tooltip: 'Redo',
                        onPressed: sheet.canRedo ? sheet.redo : null,
                        icon: const Icon(Icons.redo_rounded),
                      ),
                    ),
                    dense(
                      PopupMenuButton<_SheetMenu>(
                        tooltip: 'More',
                        icon: Badge(
                          isLabelVisible:
                              sheet.hiddenCount > 0 ||
                              sheet.disbursementCount > 0,
                          smallSize: 8,
                          child: const Icon(Icons.more_vert_rounded),
                        ),
                        onSelected: (v) => _onMenu(v, ctx),
                        itemBuilder: (_) => [
                          item(
                            _SheetMenu.columns,
                            Icons.view_column_outlined,
                            sheet.hiddenCount > 0
                                ? 'Columns (${sheet.hiddenCount} hidden)'
                                : 'Columns',
                          ),
                          item(
                            _SheetMenu.resetZoom,
                            Icons.zoom_out_map_rounded,
                            'Reset Zoom',
                          ),
                          if (canAdd)
                            item(
                              _SheetMenu.addEmployees,
                              Icons.person_add_alt_1_outlined,
                              'Add Employees',
                            ),
                          if (run.canEdit && canBulk)
                            item(
                              _SheetMenu.bulkUpdate,
                              Icons.upload_file_outlined,
                              'Bulk Update',
                            ),
                          if (canBulk)
                            item(
                              _SheetMenu.uploadHistory,
                              Icons.history_rounded,
                              'Upload History',
                            ),
                          if (canPdf)
                            item(
                              _SheetMenu.exportPdf,
                              Icons.picture_as_pdf_outlined,
                              'Export PDF',
                            ),
                          if (canExcel)
                            item(
                              _SheetMenu.exportExcel,
                              Icons.table_view_outlined,
                              'Export Excel',
                            ),
                          if (canDisburse)
                            item(
                              _SheetMenu.disbursement,
                              Icons.payments_outlined,
                              sheet.disbursementCount > 0
                                  ? 'Disbursement (${sheet.disbursementCount})'
                                  : 'Disbursement',
                            ),
                        ],
                      ),
                    ),
                  ],
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                      child: CustomTextFormField(
                        controller: _search,
                        hint: 'Search employee, ID...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _search.text.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear',
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: sheet.canFilter
                            ? IconButton(
                                tooltip: 'Filter',
                                onPressed: _openLocationFilter,
                                icon: Badge(
                                  isLabelVisible: sheet.filterCount > 0,
                                  label: Text('${sheet.filterCount}'),
                                  child: const Icon(Icons.filter_alt_rounded),
                                ),
                              )
                            : null,
                        maxLines: 1,
                        onChanged: (v) => _onSearch(v ?? ''),
                      ),
                    ),
                  ),
                ),
              ],
              body: _body(sheet, run, pinning, bottomInset),
            ),
          ),
          if (sheet.visibleRows.isNotEmpty && !run.isCalculating)
            Positioned.fill(
              child: PayrollSheetBreakdownPanel(
                provider: sheet,
                onOpenComponents: _openComponents,
                bottomInset: bottomInset,
              ),
            ),
        ],
      ),
    );
  }
}

/// What the menu handlers need of the run.
class PayrollDetailsContext {
  final PayrollRunDetail run;
  final PayrollRunPermissions can;
  final bool canPin;

  const PayrollDetailsContext({
    required this.run,
    required this.can,
    required this.canPin,
  });
}

/// Disbursement: tick who to pay on the sheet, then take them to the Payroll
/// Disbursement page.
class _DisbursementSheet extends StatelessWidget {
  final PayrollRunSheetProvider sheet;
  final void Function(bool withSelection) onOpen;

  const _DisbursementSheet({required this.sheet, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sheet,
      builder: (context, _) {
        final count = sheet.disbursementCount;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 8,
                children: [
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 0, 16),
                      child: Text('Disbursement'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ],
              ),
              const Divider(height: 1),
              ListTile(
                dense: true,
                leading: const Icon(Icons.payments_outlined),
                title: const Text('Disburse Selected'),
                subtitle: Text(
                  count > 0
                      ? 'Pay $count employee(s) on the Disbursement page'
                      : 'Tick someone in the Disbursed column first',
                ),
                enabled: count > 0,
                onTap: () {
                  Navigator.pop(context);
                  onOpen(true);
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Open Payroll Disbursement'),
                subtitle: const Text(
                  'Pay, part-pay or hold salaries for this run',
                ),
                onTap: () {
                  Navigator.pop(context);
                  onOpen(false);
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.done_all_rounded),
                title: const Text('Select All Unpaid'),
                subtitle: const Text('Everyone on screen still awaiting pay'),
                onTap: () {
                  final n = sheet.selectAllUnpaid();
                  CustomToast.showToast(
                    'Selected $n unpaid employee(s) for disbursement',
                    type: ToastType.success,
                  );
                  Navigator.pop(context);
                },
              ),
              if (count > 0)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.deselect_rounded),
                  title: Text('Deselect All ($count)'),
                  onTap: () {
                    sheet.clearDisbursement();
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
