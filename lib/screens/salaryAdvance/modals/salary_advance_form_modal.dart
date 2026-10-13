import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_advance_utils.dart';

// ── Salary Advance Form Modal (create + edit) ───────────────────────────────

/// Create form, or — with [initialDetails] — the edit form opened from the
/// details screen. Like every form modal it doesn't call the API: it validates
/// and pops the request body for the caller.
///
/// Create can import a `NOT_MIGRATED` Emergency Advance record: the toggle
/// lists the company's records, picking one fills the form (employee, amount,
/// pay period, one installment, reason, remarks) and sends its id as
/// `source_emergency_record`. The backend copies nothing from the record and
/// refuses a different employee, so the employee is locked once one is picked.
///
/// In both modes the pay periods are fetched for the chosen employee, because
/// a period whose payroll is already approved for them can't take an advance —
/// the form says so and blocks submit rather than letting the API refuse it.
class SalaryAdvanceFormModal extends StatefulWidget {
  final int? defaultCompanyId;

  /// Non-null opens the edit form for this advance (employee read-only).
  final SalaryAdvanceDetailModel? initialDetails;

  const SalaryAdvanceFormModal({
    super.key,
    this.defaultCompanyId,
    this.initialDetails,
  });

  bool get isEdit => initialDetails != null;

  @override
  State<SalaryAdvanceFormModal> createState() => _SalaryAdvanceFormModalState();
}

class _SalaryAdvanceFormModalState extends State<SalaryAdvanceFormModal> {
  final _advanceAmountController = TextEditingController();
  final _advanceDateController = TextEditingController();
  final _recoveryInstallmentsController = TextEditingController(text: '1');
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();
  final _importSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;
  Timer? _payPeriodSearchDebounce;
  Timer? _importSearchDebounce;

  DateTime? _advanceDate;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPayPeriodId;

  bool _importMode = false;
  SalaryAdvanceEmergencyRecordModel? _sourceRecord;

  bool get _isEdit => widget.isEdit;

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.defaultCompanyId;

    // See the matching comment in _SalaryAdvanceManagementState.initState —
    // SearchableDropdown's search box has no onChanged of its own, so the
    // actual server-side search request is driven by listening on the
    // controller directly.
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _payPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    final details = widget.initialDetails;
    if (details != null) {
      _selectedEmployeeId = details.employeeId;
      _selectedPayPeriodId = details.recoveryStartPeriodId;
      _advanceDate = details.advanceDate;
      if (details.advanceDate != null) {
        _advanceDateController.text = _dateParam(details.advanceDate!);
      }
      _advanceAmountController.text = _trimTrailingZeros(details.advanceAmount);
      _recoveryInstallmentsController.text = details.recoveryInstallments
          .toString();
      _reasonController.text = details.reason;
      _remarksController.text = details.remarks;
    } else {
      _advanceDate = DateTime.now();
      _advanceDateController.text = _dateParam(_advanceDate!);
    }
    _advanceAmountController.addListener(_rebuild);
    _recoveryInstallmentsController.addListener(_rebuild);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _selectedCompanyId;
      if (companyId == null) return;
      final provider = context.read<SalaryAdvanceManagementProvider>();
      if (_isEdit) {
        // Employee is fixed, so only the pay periods (judged against them) matter.
        provider.reloadFormPayPeriods(
          companyId: companyId,
          employeeId: _selectedEmployeeId,
        );
      } else {
        provider.clearImportableRecords();
        provider.loadFormEntities(companyId: companyId);
      }
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static String _dateParam(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// `5000.00` → `5000`, `5000.50` → `5000.5`, so the edit field doesn't open
  /// with noise the user didn't type.
  static String _trimTrailingZeros(String amount) {
    final value = double.tryParse(amount);
    if (value == null) return amount;
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
    });
  }

  void _onPayPeriodSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _payPeriodSearchDebounce?.cancel();
    _payPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().searchFormPayPeriods(
        companyId: companyId,
        query: _payPeriodSearchController.text,
      );
    });
  }

  void _onImportSearchChanged(String value) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _importSearchDebounce?.cancel();
    _importSearchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().fetchImportableRecords(
        companyId: companyId,
        search: value.trim(),
      );
    });
  }

  @override
  void dispose() {
    _advanceAmountController.dispose();
    _advanceDateController.dispose();
    _recoveryInstallmentsController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _payPeriodSearchController.dispose();
    _importSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    _payPeriodSearchDebounce?.cancel();
    _importSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
      _selectedPayPeriodId = null;
      _sourceRecord = null;
    });
    _employeeSearchController.clear();
    _payPeriodSearchController.clear();
    _importSearchController.clear();
    final provider = context.read<SalaryAdvanceManagementProvider>();
    provider.clearImportableRecords();
    if (id != null) {
      await provider.loadFormEntities(companyId: id);
      if (_importMode && mounted) {
        await provider.fetchImportableRecords(companyId: id);
      }
    }
  }

  Future<void> _onEmployeeChanged(String? id) async {
    if (id == _selectedEmployeeId) return;
    setState(() {
      _selectedEmployeeId = id;
      // Periods are judged per employee, so the old pick may no longer apply.
      _selectedPayPeriodId = null;
    });
    _employeeSearchController.clear();
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await context.read<SalaryAdvanceManagementProvider>().reloadFormPayPeriods(
      companyId: companyId,
      employeeId: id,
    );
  }

  Future<void> _onImportToggled(bool on) async {
    setState(() {
      _importMode = on;
      if (!on) _sourceRecord = null;
    });
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final provider = context.read<SalaryAdvanceManagementProvider>();
    if (on) {
      _importSearchController.clear();
      await provider.fetchImportableRecords(companyId: companyId);
    } else {
      provider.clearImportableRecords();
    }
  }

  /// Fills the form from the picked record: same employee, amount and pay
  /// period, recovered in one installment unless changed. Picking the picked
  /// record again deselects it (and unlocks the employee).
  Future<void> _onRecordPicked(SalaryAdvanceEmergencyRecordModel record) async {
    if (_sourceRecord?.id == record.id) {
      setState(() => _sourceRecord = null);
      return;
    }
    setState(() {
      _sourceRecord = record;
      _selectedEmployeeId = record.employeeId;
      _selectedPayPeriodId = record.payPeriodId;
      _advanceAmountController.text = _trimTrailingZeros(record.amount);
      _recoveryInstallmentsController.text = '1';
      if (record.reason.isNotEmpty) _reasonController.text = record.reason;
      if (record.remarks.isNotEmpty) _remarksController.text = record.remarks;
    });
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await context.read<SalaryAdvanceManagementProvider>().reloadFormPayPeriods(
      companyId: companyId,
      employeeId: record.employeeId,
    );
  }

  Future<void> _pickAdvanceDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (_advanceDate != null && !_advanceDate!.isAfter(today))
          ? _advanceDate!
          : today,
      firstDate: DateTime(2000),
      // The backend refuses a future advance date.
      lastDate: today,
    );
    if (picked == null) return;
    setState(() {
      _advanceDate = picked;
      _advanceDateController.text = _dateParam(picked);
    });
  }

  /// The chosen pay period, if it's an option the form knows about.
  SalaryAdvancePayPeriodModel? _selectedPayPeriod(
    List<SalaryAdvancePayPeriodModel> options,
  ) {
    final id = _selectedPayPeriodId;
    if (id == null) return null;
    for (final period in options) {
      if (period.id == id) return period;
    }
    return null;
  }

  /// Pay-period options plus the current pick when the (employee-scoped) list
  /// doesn't hold it — the record being imported or the advance being edited
  /// can name a period that isn't a valid recovery start any more, and the
  /// dropdown can only show what is in its items.
  List<SalaryAdvancePayPeriodModel> _payPeriodItems(
    List<SalaryAdvancePayPeriodModel> loaded,
  ) {
    final id = _selectedPayPeriodId;
    if (id == null || loaded.any((p) => p.id == id)) return loaded;
    final name = _sourceRecord?.payPeriodName.isNotEmpty == true
        ? _sourceRecord!.payPeriodName
        : widget.initialDetails?.recoveryPeriodName ?? '';
    if (name.isEmpty) return loaded;
    return [SalaryAdvancePayPeriodModel(id: id, periodName: name), ...loaded];
  }

  /// Employee options plus the one the form is fixed to (an imported record's,
  /// or the advance being edited) when the loaded page doesn't include them.
  List<SalaryAdvanceEmployeeOptionModel> _employeeItems(
    List<SalaryAdvanceEmployeeOptionModel> loaded,
  ) {
    final id = _selectedEmployeeId;
    if (id == null || loaded.any((e) => e.employeeId == id)) return loaded;
    final name =
        _sourceRecord?.employeeName ?? widget.initialDetails?.displayName ?? '';
    return [
      SalaryAdvanceEmployeeOptionModel(
        employeeId: id,
        firstName: name,
        middleName: '',
        lastName: '',
      ),
      ...loaded,
    ];
  }

  double? get _installmentPreview {
    final amount = double.tryParse(_advanceAmountController.text.trim());
    final installments = int.tryParse(
      _recoveryInstallmentsController.text.trim(),
    );
    if (amount == null || amount <= 0) return null;
    if (installments == null || installments < 1) return null;
    return amount / installments;
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'employee': _selectedEmployeeId,
      'advance_amount':
          double.tryParse(_advanceAmountController.text.trim()) ?? 0,
      'advance_date': _advanceDateController.text.trim(),
      'recovery_installments':
          int.tryParse(_recoveryInstallmentsController.text.trim()) ?? 1,
      'recovery_start_period': _selectedPayPeriodId,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
      if (!_isEdit && _sourceRecord != null)
        'source_emergency_record': _sourceRecord!.id,
    };
  }

  void _submit() {
    if (_selectedCompanyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }
    if (_selectedEmployeeId == null) {
      CustomToast.showToast(
        'Please select an employee',
        type: ToastType.warning,
      );
      return;
    }
    final amount = double.tryParse(_advanceAmountController.text.trim());
    if (amount == null || amount <= 0) {
      CustomToast.showToast(
        'Please enter a valid advance amount',
        type: ToastType.warning,
      );
      return;
    }
    if (_advanceDate == null) {
      CustomToast.showToast(
        'Please select an advance date',
        type: ToastType.warning,
      );
      return;
    }
    if (_advanceDate!.isAfter(DateTime.now())) {
      CustomToast.showToast(
        'Advance date cannot be in the future',
        type: ToastType.warning,
      );
      return;
    }
    final installments = int.tryParse(
      _recoveryInstallmentsController.text.trim(),
    );
    if (installments == null || installments < 1) {
      CustomToast.showToast(
        'Please enter valid recovery installments',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(
        'Please select a recovery start period',
        type: ToastType.warning,
      );
      return;
    }
    if (_reasonController.text.trim().isEmpty) {
      CustomToast.showToast('Please enter a reason', type: ToastType.warning);
      return;
    }

    Navigator.pop(context, _buildPayload());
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
              icon: _isEdit
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit ? 'Edit Salary Advance' : 'Create Salary Advance',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<SalaryAdvanceManagementProvider>();
    final payPeriods = _payPeriodItems(provider.formPayPeriods);
    final selectedPeriod = _selectedPayPeriod(payPeriods);
    // Only meaningful once an employee is chosen: the id is that employee's
    // approved, unpaid payroll run for the period.
    final payrollApproved =
        _selectedEmployeeId != null &&
        selectedPeriod?.approvedPayrollRunId != null;
    final employeeLocked = _isEdit || _sourceRecord != null;
    final preview = _installmentPreview;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (!_isEdit) ...[
            CompanyFilterDropdown<SalaryAdvanceCompanyModel>(
              isRequired: true,
              items: provider.filterCompanies,
              displayText: (c) => c.name,
              idOf: (c) => c.id,
              selectedId: _selectedCompanyId,
              searchController: _companySearchController,
              onChanged: (id) => _onCompanyChanged(id as int?),
            ),
            const SizedBox(height: 8),

            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _importMode,
              onChanged: _selectedCompanyId == null ? null : _onImportToggled,
              title: const Text(
                'Import from Emergency Advance & Early Payouts',
              ),
            ),
            if (_importMode) ...[
              _EmergencyRecordPicker(
                provider: provider,
                companyId: _selectedCompanyId,
                searchController: _importSearchController,
                selectedId: _sourceRecord?.id,
                onSearchChanged: _onImportSearchChanged,
                onPicked: _onRecordPicked,
              ),
              if (_sourceRecord != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Importing emergency advance #${_sourceRecord!.id} for '
                    '${_sourceRecord!.employeeName}, ${_sourceRecord!.payPeriodName}. '
                    'It is marked Migrated once this advance is created.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
            ],
            const SizedBox(height: 16),
          ],

          EntityFilterDropdown<SalaryAdvanceEmployeeOptionModel>(
            isRequired: true,
            label: 'Employee',
            icon: Icons.badge_outlined,
            defaultValue: 'Select Employee',
            // An imported record fixes the employee: the server refuses a mismatch.
            enabled: _selectedCompanyId != null && !employeeLocked,
            items: _employeeItems(provider.formEmployees),
            displayText: employeeOptionDisplay,
            idOf: (e) => e.employeeId,
            selectedId: _selectedEmployeeId,
            searchController: _employeeSearchController,
            isLoading: provider.formEmployeesLoading,
            hasMore: provider.formEmployeesHasMore,
            isLoadingMore: provider.formEmployeesLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormEmployees(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) => _onEmployeeChanged(id as String?),
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _advanceAmountController,
            label: 'Advance Amount',
            hint: 'e.g. 40000',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              InputFormatting.toDecimalPlaces(decimalPlaces: 2),
            ],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _advanceDateController,
            label: 'Advance Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickAdvanceDate,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Advance date cannot be in the future.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
            isRequired: true,
            label: 'Recovery Start Period',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Pay Period',
            enabled: _selectedCompanyId != null,
            items: payPeriods,
            displayText: payPeriodOptionDisplay,
            idOf: (p) => p.id,
            selectedId: _selectedPayPeriodId,
            searchController: _payPeriodSearchController,
            isLoading: provider.formPayPeriodsLoading,
            hasMore: provider.formPayPeriodsHasMore,
            isLoadingMore: provider.formPayPeriodsLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormPayPeriods(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) {
              setState(() => _selectedPayPeriodId = id as int?);
              _payPeriodSearchController.clear();
            },
          ),
          if (payrollApproved) ...[
            const SizedBox(height: 12),
            InfoCard(
              info:
                  "This employee's payroll for ${selectedPeriod?.periodName ?? 'this period'} is already approved, so an advance can't be raised against it. Request an early payout instead, or choose a later recovery period.",
              color: Colors.amber,
              fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
            ),
          ],
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _recoveryInstallmentsController,
            label: 'Recovery Installments',
            hint: 'e.g. 1',
            textInputType: TextInputType.number,
            inputFormatters: [InputFormatting.digitsOnly],
          ),
          if (preview != null) ...[
            const SizedBox(height: 8),
            Text(
              'Monthly deduction: ${formatAmount(preview.toStringAsFixed(2))}',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _reasonController,
            label: 'Reason',
            hint: 'e.g. Personal financial requirements',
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
            onPressed: payrollApproved ? null : _submit,
            icon: const Icon(Icons.save_rounded),
            label: Text(
              _isEdit ? 'Update Salary Advance' : 'Create Salary Advance',
            ),
          ),
        ],
      ),
    );
  }
}

// ── Emergency record picker ─────────────────────────────────────────────────

/// The company's `NOT_MIGRATED` emergency advance records: a search box and a
/// bounded, scrollable list to tick one from. State lives in the provider.
class _EmergencyRecordPicker extends StatelessWidget {
  final SalaryAdvanceManagementProvider provider;
  final int? companyId;
  final TextEditingController searchController;
  final int? selectedId;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<SalaryAdvanceEmergencyRecordModel> onPicked;

  const _EmergencyRecordPicker({
    required this.provider,
    required this.companyId,
    required this.searchController,
    required this.selectedId,
    required this.onSearchChanged,
    required this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final records = provider.importableRecords;
    final status = provider.importableStatus;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextFormField(
            isDense: true,
            controller: searchController,
            hint: 'Search by employee name, ID or pay period',
            prefixIcon: const Icon(Icons.search_rounded),
            onChanged: (v) => onSearchChanged(v ?? ''),
            maxLines: 1,
          ),
          const SizedBox(height: 8),
          if (status == DataUiStatus.loading || status == DataUiStatus.initial)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (status == DataUiStatus.error)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                provider.importableError ??
                    'Could not load emergency advance records.',
                style: textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            )
          else if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: Text(
                  'No records to import.',
                  style: textTheme.labelLarge,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount:
                    records.length + (provider.importableHasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == records.length) {
                    return Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed:
                            provider.importableLoadingMore || companyId == null
                            ? null
                            : () => provider.loadMoreImportableRecords(
                                companyId: companyId!,
                              ),
                        child: provider.importableLoadingMore
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Load More'),
                      ),
                    );
                  }
                  final record = records[index];
                  final selected = record.id == selectedId;
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    selected: selected,
                    leading: Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: selected ? Theme.of(context).primaryColor : null,
                    ),
                    title: Text(
                      '${record.employeeName} (${record.employeeId})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${record.payPeriodName}  •  ${formatAmount(record.amount)}  •  ${formatDate(record.createdAt)}',
                    ),
                    trailing: record.hasSyncIssue
                        ? const Tooltip(
                            message:
                                'Payroll for this period is already calculated',
                            child: Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.orange,
                            ),
                          )
                        : null,
                    onTap: () => onPicked(record),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
