import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../../models/salaryAdvance/my_early_payout_models.dart';
import '../../../providers/salaryAdvanceProviders/early_payout_employee_source.dart';
import '../../../providers/salaryAdvanceProviders/early_payouts_provider_base.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/early_payout_prefill.dart';
import '../utils/my_early_payout_widgets.dart';

/// What the form hands back: the caller does the create / update API call.
/// [payrollRunId] (and, for the employee-facing feature, [employeeId]) are only
/// set when creating — a request's run and employee can't change. [companyId] is
/// only set when creating; the self-service payload leaves it out.
class EarlyPayoutFormResult {
  final int? companyId;
  final int? payrollRunId;
  final String? employeeId;
  final String reason;
  final String remarks;

  const EarlyPayoutFormResult({
    this.companyId,
    this.payrollRunId,
    this.employeeId,
    required this.reason,
    required this.remarks,
  });
}

/// Create / edit form for an early payout request, shared by My Early Payouts
/// and Employee Early Payouts.
///
/// Creating picks a company (it scopes the payroll-run lookup) and one of its
/// payroll runs, then — when handed an [employeeSource] — an employee of that
/// run (disabled until a run is picked), then takes the reason and optional
/// remarks. It only produces a Draft; submitting for approval is a separate
/// action on the details page. Editing can only change the reason and remarks,
/// so the run (and employee) are shown read-only.
///
/// A [prefill] (sent by a screen that found the payroll approved — see
/// [EarlyPayoutPrefill]) opens the form with the run, employee and text already
/// chosen. It only saves the user those picks: nothing is submitted until they
/// press Create Request.
class EarlyPayoutFormModal extends StatefulWidget {
  final EarlyPayoutsProviderBase? provider;
  final EarlyPayoutEmployeeSource? employeeSource;
  final int? defaultCompanyId;
  final MyEarlyPayoutDetailModel? initialDetails;
  final EarlyPayoutPrefill? prefill;

  /// Edit mode only: whether to say whose request it is (the employee-facing
  /// feature; a self-service request is always the signed-in employee's own).
  final bool showEmployee;

  /// [provider] feeds the company and payroll-run dropdowns; pass an
  /// [employeeSource] to add the run-scoped Employee field.
  const EarlyPayoutFormModal.create({
    super.key,
    required EarlyPayoutsProviderBase this.provider,
    this.employeeSource,
    this.defaultCompanyId,
    this.prefill,
  }) : initialDetails = null,
       showEmployee = false;

  const EarlyPayoutFormModal.edit({
    super.key,
    required MyEarlyPayoutDetailModel this.initialDetails,
    this.showEmployee = false,
  }) : provider = null,
       employeeSource = null,
       defaultCompanyId = null,
       prefill = null;

  bool get isEdit => initialDetails != null;

  @override
  State<EarlyPayoutFormModal> createState() => _EarlyPayoutFormModalState();
}

class _EarlyPayoutFormModalState extends State<EarlyPayoutFormModal> {
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _runSearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();

  Timer? _runSearchDebounce;
  Timer? _employeeSearchDebounce;

  int? _selectedCompanyId;
  int? _selectedRunId;
  String? _selectedEmployeeId;

  EarlyPayoutsProviderBase get _provider => widget.provider!;

  @override
  void initState() {
    super.initState();
    final details = widget.initialDetails;
    if (details != null) {
      _reasonController.text = details.reason;
      _remarksController.text = details.remarks ?? '';
      return;
    }

    final prefill = widget.prefill;
    _selectedCompanyId = prefill?.companyId ?? widget.defaultCompanyId;
    if (prefill != null) {
      _selectedRunId = prefill.payrollRunId;
      // A self-service request has no employee to pick.
      if (widget.employeeSource != null) {
        _selectedEmployeeId = prefill.employeeId;
      }
      _reasonController.text = prefill.reason;
      _remarksController.text = prefill.remarks;
    }
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side searches are driven by listening on the controllers.
    _runSearchController.addListener(_onRunSearchChanged);
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final companyId = _selectedCompanyId;
      if (!mounted || companyId == null) return;
      await _provider.loadFormRuns(companyId: companyId);
      final runId = _selectedRunId;
      final source = widget.employeeSource;
      if (!mounted || runId == null || source == null) return;
      await source.loadFormEmployees(companyId: companyId, payrollRunId: runId);
    });
  }

  /// The loaded runs plus the prefilled one, which may not be on the first page.
  List<MyEarlyPayoutRunOptionModel> _runItems(
    List<MyEarlyPayoutRunOptionModel> loaded,
  ) {
    final prefill = widget.prefill;
    if (prefill == null ||
        _selectedRunId != prefill.payrollRunId ||
        loaded.any((run) => run.id == prefill.payrollRunId)) {
      return loaded;
    }
    return [
      MyEarlyPayoutRunOptionModel(
        id: prefill.payrollRunId,
        runName: '',
        periodName: prefill.periodName ?? '',
      ),
      ...loaded,
    ];
  }

  /// The loaded employees plus the prefilled one, for the same reason.
  List<EarlyPayoutEmployeeOptionModel> _employeeItems(
    List<EarlyPayoutEmployeeOptionModel> loaded,
  ) {
    final prefill = widget.prefill;
    final id = _selectedEmployeeId;
    if (prefill == null ||
        id == null ||
        id != prefill.employeeId ||
        loaded.any((employee) => employee.employeeId == id)) {
      return loaded;
    }
    return [
      EarlyPayoutEmployeeOptionModel(
        employeeId: id,
        firstName: prefill.employeeName ?? '',
      ),
      ...loaded,
    ];
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _runSearchController.dispose();
    _employeeSearchController.dispose();
    _runSearchDebounce?.cancel();
    _employeeSearchDebounce?.cancel();
    super.dispose();
  }

  void _onRunSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _runSearchDebounce?.cancel();
    _runSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFormRuns(
        companyId: companyId,
        query: _runSearchController.text,
      );
    });
  }

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    final runId = _selectedRunId;
    final source = widget.employeeSource;
    if (source == null || companyId == null || runId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      source.searchFormEmployees(
        companyId: companyId,
        payrollRunId: runId,
        query: _employeeSearchController.text,
      );
    });
  }

  /// Drops the employee pick and its options — they belong to one run.
  void _resetEmployee() {
    _selectedEmployeeId = null;
    _employeeSearchDebounce?.cancel();
    _employeeSearchController.clear();
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedRunId = null;
      _resetEmployee();
    });
    _runSearchDebounce?.cancel();
    _runSearchController.clear();
    widget.employeeSource?.clearFormEmployees();
    if (id == null) {
      _provider.clearFormRuns();
    } else {
      await _provider.loadFormRuns(companyId: id);
    }
  }

  Future<void> _onRunChanged(int? id) async {
    setState(() {
      _selectedRunId = id;
      _resetEmployee();
    });
    _runSearchController.clear();
    final source = widget.employeeSource;
    final companyId = _selectedCompanyId;
    if (source == null) return;
    if (id == null || companyId == null) {
      source.clearFormEmployees();
    } else {
      await source.loadFormEmployees(companyId: companyId, payrollRunId: id);
    }
  }

  void _submit() {
    final companyId = _selectedCompanyId;
    if (!widget.isEdit) {
      if (_selectedRunId == null) {
        CustomToast.showToast(
          companyId == null
              ? 'Please select a company and a payroll run'
              : 'Please select a payroll run',
          type: ToastType.warning,
        );
        return;
      }
      if (widget.employeeSource != null && _selectedEmployeeId == null) {
        CustomToast.showToast(
          'Please select an employee',
          type: ToastType.warning,
        );
        return;
      }
    }
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      CustomToast.showToast('Please enter a reason', type: ToastType.warning);
      return;
    }
    Navigator.pop(
      context,
      EarlyPayoutFormResult(
        companyId: widget.isEdit ? null : companyId,
        payrollRunId: widget.isEdit ? null : _selectedRunId,
        employeeId: widget.isEdit ? null : _selectedEmployeeId,
        reason: reason,
        remarks: _remarksController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.isEdit
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Early Payout Request'
                  : 'Request Early Payout',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (widget.isEdit)
                    _fixedSummary(widget.initialDetails!)
                  else
                    ListenableBuilder(
                      listenable: _provider,
                      builder: (context, _) => Column(children: _scopeFields()),
                    ),
                  CustomTextFormField(
                    isRequired: true,
                    controller: _reasonController,
                    label: 'Reason for Early Payout',
                    hint: 'e.g. Medical emergency',
                    minLines: 3,
                    maxLines: 7,
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _remarksController,
                    label: 'Remarks',
                    hint: 'Optional remarks',
                    minLines: 2,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit ? Icons.save_rounded : Icons.send_rounded,
                    ),
                    label: Text(
                      widget.isEdit ? 'Save Changes' : 'Create Request',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Company → Payroll Run (→ Employee), each scoped on the one before.
  List<Widget> _scopeFields() {
    final provider = _provider;
    final source = widget.employeeSource;
    return [
      CompanyFilterDropdown<MyEarlyPayoutCompanyModel>(
        isRequired: true,
        items: provider.companies,
        displayText: (company) => company.name,
        idOf: (company) => company.id,
        selectedId: _selectedCompanyId,
        searchController: _companySearchController,
        filterLocally: true,
        onChanged: (id) => _onCompanyChanged(id as int?),
      ),
      const SizedBox(height: 16),
      EntityFilterDropdown<MyEarlyPayoutRunOptionModel>(
        isRequired: true,
        label: 'Payroll Run',
        icon: Icons.event_repeat_rounded,
        defaultValue: 'Select Payroll Run',
        enabled: _selectedCompanyId != null,
        items: _runItems(provider.formRuns),
        displayText: (run) => run.displayName,
        idOf: (run) => run.id,
        selectedId: _selectedRunId,
        searchController: _runSearchController,
        isLoading: provider.formRunsLoading,
        hasMore: provider.formRunsHasMore,
        isLoadingMore: provider.formRunsLoadingMore,
        onLoadMore: _selectedCompanyId == null
            ? null
            : () => provider.loadMoreFormRuns(companyId: _selectedCompanyId!),
        onChanged: (id) => _onRunChanged(id as int?),
      ),
      const SizedBox(height: 16),
      if (source != null) ...[
        EntityFilterDropdown<EarlyPayoutEmployeeOptionModel>(
          isRequired: true,
          label: 'Employee',
          icon: Icons.badge_outlined,
          defaultValue: 'Select Employee',
          enabled: _selectedRunId != null,
          disabledHint: 'Select a payroll run first',
          items: _employeeItems(source.formEmployees),
          displayText: (employee) => employee.displayName,
          idOf: (employee) => employee.employeeId,
          selectedId: _selectedEmployeeId,
          searchController: _employeeSearchController,
          isLoading: source.formEmployeesLoading,
          hasMore: source.formEmployeesHasMore,
          isLoadingMore: source.formEmployeesLoadingMore,
          onLoadMore: _selectedCompanyId == null || _selectedRunId == null
              ? null
              : () => source.loadMoreFormEmployees(
                  companyId: _selectedCompanyId!,
                  payrollRunId: _selectedRunId!,
                ),
          onChanged: (id) {
            setState(() => _selectedEmployeeId = id as String?);
            _employeeSearchController.clear();
          },
        ),
        const SizedBox(height: 16),
      ],
    ];
  }

  /// The run (and, for an employee's request, the employee) an edit can't change.
  Widget _fixedSummary(MyEarlyPayoutDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    final employee = details.employee;
    final runLabel = earlyPayoutRunDisplay(
      payPeriodName: details.payPeriodName,
      payrollRunName: details.payrollRunName,
      payrollRunId: details.payrollRunId,
      textStyle: textTheme.bodySmall,
    );
    Widget line(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(label, style: textTheme.labelMedium),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: Colors.blueGrey.withAlpha(40),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (widget.showEmployee && employee.fullName.isNotEmpty)
              line('Employee', '${employee.fullName} (${employee.employeeId})'),
            runLabel,
          ],
        ),
      ),
    );
  }
}
