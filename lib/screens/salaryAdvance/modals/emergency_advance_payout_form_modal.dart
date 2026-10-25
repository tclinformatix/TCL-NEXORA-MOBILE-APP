import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../models/salaryAdvance/my_early_payout_models.dart';
import '../../../providers/salaryAdvanceProviders/emergency_advance_payout_form_provider.dart';
import '../../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/sections/payroll_breakdown_view.dart'
    show formatPayrollAmount;
import '../utils/emergency_advance_payout_widgets.dart';
import '../utils/salary_advance_headroom_widgets.dart' show AdvanceAmountField;

/// What the create sheet pops with: the record it saved, or the id of the open
/// record that already covers the chosen employee and pay period (the user chose
/// to go there instead).
class EmergencyAdvanceCreateResult {
  final EmergencyAdvancePayoutDetail? record;
  final int? openRecordId;

  const EmergencyAdvanceCreateResult.saved(
    EmergencyAdvancePayoutDetail this.record,
  ) : openRecordId = null;

  const EmergencyAdvanceCreateResult.openExisting(int this.openRecordId)
    : record = null;
}

/// What the edit sheet hands back; the caller does the update call.
class EmergencyAdvanceEditResult {
  final double amount;
  final String reason;
  final String remarks;

  const EmergencyAdvanceEditResult({
    required this.amount,
    required this.reason,
    required this.remarks,
  });
}

/// "9600" or "9600.50" — the amount as a text field should show it.
String emergencyAdvanceAmountText(double? amount) {
  if (amount == null) return '';
  return amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(2);
}

const _amountPrefix = Padding(
  padding: EdgeInsets.only(right: 4),
  child: Text('৳'),
);

/// Whether [amount] is a valid request up to [max] (cent-rounding tolerant).
bool _withinMax(double amount, double? max) =>
    max == null || amount <= max + 0.005;

// ── Create ────────────────────────────────────────────────────────────────────

/// The create sheet: Company → Employee → Pay Period, then whatever the server
/// says that pay period allows (see [EmergencyAdvancePayoutFormProvider]).
///
/// Recording moves no money. The pay period decides how the request will be
/// resolved, and the sheet shows what that flow can pay:
///
/// * the employee's payroll is approved and unpaid → paid from payroll, up to the
///   salary still outstanding;
/// * payroll is not approved → only a salary advance can meet it, up to the
///   employee's advance headroom (basic-salary and projected-net-pay caps);
/// * anything else → blocked, with the reason (and a way to the open record that
///   already covers it, when that is the reason).
///
/// The amount is held to that maximum here and again on the server; a refusal
/// stays in the sheet as a banner, so it can be read and corrected.
class EmergencyAdvancePayoutCreateModal extends StatelessWidget {
  final List<MyEarlyPayoutCompanyModel> companies;
  final int? defaultCompanyId;

  const EmergencyAdvancePayoutCreateModal({
    super.key,
    required this.companies,
    this.defaultCompanyId,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => EmergencyAdvancePayoutFormProvider(
        repository: context.read<EmergencyAdvancePayoutRepository>(),
        companyId: defaultCompanyId,
      )..loadEmployees(),
      child: _CreateForm(companies: companies),
    );
  }
}

class _CreateForm extends StatefulWidget {
  final List<MyEarlyPayoutCompanyModel> companies;

  const _CreateForm({required this.companies});

  @override
  State<_CreateForm> createState() => _CreateFormState();
}

class _CreateFormState extends State<_CreateForm> {
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _periodSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;
  Timer? _periodSearchDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side searches are driven by listening on the controllers.
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _periodSearchController.addListener(_onPeriodSearchChanged);
    _amountController.addListener(_rebuild);
    _reasonController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _periodSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    _periodSearchDebounce?.cancel();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  EmergencyAdvancePayoutFormProvider get _provider =>
      context.read<EmergencyAdvancePayoutFormProvider>();

  void _onEmployeeSearchChanged() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchEmployees(_employeeSearchController.text);
    });
  }

  void _onPeriodSearchChanged() {
    _periodSearchDebounce?.cancel();
    _periodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchPeriods(_periodSearchController.text);
    });
  }

  Future<void> _onCompanyChanged(int? id) async {
    _amountController.clear();
    _employeeSearchController.clear();
    _periodSearchController.clear();
    await _provider.selectCompany(id);
  }

  Future<void> _onEmployeeChanged(String? id) async {
    _amountController.clear();
    _periodSearchController.clear();
    _employeeSearchController.clear();
    await _provider.selectEmployee(id);
  }

  Future<void> _onPeriodChanged(int? id) async {
    final provider = _provider;
    _amountController.clear();
    _periodSearchController.clear();
    await provider.selectPeriod(id);
    // A newer pick (or a changed employee) may have landed while this loaded.
    if (!mounted || provider.periodId != id) return;
    _amountController.text = emergencyAdvanceAmountText(
      provider.creationState?.suggestedAmount,
    );
  }

  double? get _amount {
    final value = double.tryParse(_amountController.text.trim());
    return value != null && value > 0 ? value : null;
  }

  bool _amountOk(EmergencyAdvanceCreationState state) {
    final amount = _amount;
    return amount != null && _withinMax(amount, state.maxAmount);
  }

  bool _canSubmit(EmergencyAdvancePayoutFormProvider provider) {
    final state = provider.creationState;
    return !provider.isSubmitting &&
        provider.stateStatus == DataUiStatus.loaded &&
        state != null &&
        !state.isBlocked &&
        _reasonController.text.trim().isNotEmpty &&
        _amountOk(state);
  }

  Future<void> _submit() async {
    final provider = _provider;
    final amount = _amount;
    if (amount == null || !_canSubmit(provider)) return;
    final record = await provider.submit(
      amount: amount,
      reason: _reasonController.text.trim(),
      remarks: _remarksController.text.trim(),
    );
    if (record == null || !mounted) return;
    Navigator.pop(context, EmergencyAdvanceCreateResult.saved(record));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmergencyAdvancePayoutFormProvider>();
    final state = provider.creationState;
    final canFill = state != null && !state.isBlocked;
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
              icon: Icons.add_circle_outline_rounded,
              title: 'Record Emergency Request',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  ..._scopeFields(provider),
                  if (provider.employeeId != null) ...[
                    EmergencyAdvanceContextPanels(
                      employeeContext: provider.employeeContext,
                      loading: provider.contextStatus == DataUiStatus.loading,
                      error: provider.contextStatus == DataUiStatus.error
                          ? provider.contextError
                          : null,
                    ),
                    const SizedBox(height: 16),
                    _periodField(provider),
                    const SizedBox(height: 16),
                  ],
                  if (provider.periodId != null) ..._periodSection(provider),
                  if (canFill) ...[
                    CustomTextFormField(
                      isRequired: true,
                      controller: _reasonController,
                      label: 'Reason',
                      hint: 'Why does the employee need the money now?',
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
                    const SizedBox(height: 16),
                    const OutlinedInfoCard(
                      icon: Icons.shield_outlined,
                      color: Colors.green,
                      isExpanded: true,
                      message:
                          'Recording moves no money and posts nothing to '
                          'accounting. The request stays Unresolved until it '
                          'is paid from payroll or by a salary advance.',
                    ),
                  ],
                  if (provider.submitError != null)
                    OutlinedErrorCard(
                      icon: Icons.error_outline_rounded,
                      message: provider.submitError,
                      isExpanded: true,
                    ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _canSubmit(provider) ? _submit : null,
                    icon: provider.isSubmitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded),
                    label: const Text('Record Request'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Company → Employee.
  List<Widget> _scopeFields(EmergencyAdvancePayoutFormProvider provider) {
    return [
      CompanyFilterDropdown<MyEarlyPayoutCompanyModel>(
        isRequired: true,
        items: widget.companies,
        displayText: (company) => company.name,
        idOf: (company) => company.id,
        selectedId: provider.companyId,
        searchController: _companySearchController,
        filterLocally: true,
        onChanged: (id) => _onCompanyChanged(id as int?),
      ),
      const SizedBox(height: 16),
      EntityFilterDropdown<EmergencyAdvanceEmployeeOption>(
        isRequired: true,
        label: 'Employee',
        icon: Icons.badge_outlined,
        defaultValue: 'Select Employee',
        enabled: provider.companyId != null,
        disabledHint: 'Select a company first',
        items: provider.employees,
        displayText: (employee) => employee.displayName,
        idOf: (employee) => employee.employeeId,
        selectedId: provider.employeeId,
        searchController: _employeeSearchController,
        isLoading: provider.employeesLoading,
        hasMore: provider.employeesHasMore,
        isLoadingMore: provider.employeesLoadingMore,
        onLoadMore: provider.loadMoreEmployees,
        onChanged: (id) => _onEmployeeChanged(id as String?),
      ),
      const SizedBox(height: 16),
    ];
  }

  Widget _periodField(EmergencyAdvancePayoutFormProvider provider) {
    return EntityFilterDropdown<EmergencyAdvancePayPeriodOption>(
      isRequired: true,
      label: 'Pay Period',
      icon: Icons.calendar_month_outlined,
      defaultValue: 'Select the salary this is against',
      items: provider.periods,
      displayText: (period) => period.displayName,
      idOf: (period) => period.id,
      selectedId: provider.periodId,
      searchController: _periodSearchController,
      isLoading: provider.periodsLoading,
      hasMore: provider.periodsHasMore,
      isLoadingMore: provider.periodsLoadingMore,
      onLoadMore: provider.loadMorePeriods,
      onChanged: (id) => _onPeriodChanged(id as int?),
    );
  }

  /// What the period allows: the route and payroll position, the card that says
  /// what that route can pay, and the amount — or why nothing can be recorded.
  List<Widget> _periodSection(EmergencyAdvancePayoutFormProvider provider) {
    switch (provider.stateStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator.adaptive()),
          ),
        ];
      case DataUiStatus.error:
        return [
          OutlinedErrorCard(
            icon: Icons.error_outline_rounded,
            message: provider.stateError,
            isExpanded: true,
          ),
          const SizedBox(height: 16),
        ];
      case DataUiStatus.empty:
        return const [];
      case DataUiStatus.loaded:
        final state = provider.creationState;
        if (state == null) return const [];
        return [
          _routeChips(state),
          const SizedBox(height: 12),
          if (state.isBlocked)
            ..._blocked(state)
          else ...[
            if (state.isPayroll)
              EmergencyAdvancePayableCard(
                payroll: state.payroll,
                periodName: state.payPeriodName,
                amount: _amount ?? 0,
                warnings: state.warnings,
              )
            else
              EmergencyAdvanceHeadroomCard(
                evaluation: state.headroom,
                periodName: state.payPeriodName,
                amount: _amount ?? 0,
              ),
            const SizedBox(height: 16),
            _amountField(state),
            if (state.isAdvance)
              for (final warning in state.warnings)
                OutlinedInfoCard(
                  icon: Icons.warning_amber_rounded,
                  color: Colors.orange,
                  isExpanded: true,
                  message: warning,
                ),
            const SizedBox(height: 16),
          ],
        ];
    }
  }

  /// The payroll's position and the flow the request will go through.
  Widget _routeChips(EmergencyAdvanceCreationState state) {
    final route = state.route;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        GenericChip(
          label: emergencyAdvancePayrollStatusLabel(state.payroll.status),
          color: state.payroll.hasRun ? Colors.teal : Colors.blueGrey,
        ),
        if (route != null && !state.isBlocked)
          GenericChip(
            label:
                'Resolves through ${emergencyAdvanceRouteLabel(route).toLowerCase()}',
            color: emergencyAdvanceRouteColor(route),
          ),
      ],
    );
  }

  List<Widget> _blocked(EmergencyAdvanceCreationState state) {
    final existing = state.existingRecordId;
    return [
      OutlinedErrorCard(
        icon: Icons.block_rounded,
        title: 'Nothing can be recorded for this period',
        message:
            state.blockedReason ??
            'Nothing can be recorded for this employee and pay period.',
        isExpanded: true,
      ),
      if (existing != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.pop(
              context,
              EmergencyAdvanceCreateResult.openExisting(existing),
            ),
            icon: const Icon(Icons.open_in_new_rounded),
            label: Text('Open record #$existing'),
          ),
        ),
      const SizedBox(height: 16),
    ];
  }

  /// The Create Salary Advance form's amount field: typed, or set with the
  /// slider and quick picks once the route's limit is known.
  Widget _amountField(EmergencyAdvanceCreationState state) {
    final max = state.maxAmount;
    return AdvanceAmountField(
      label: 'Amount Needed',
      controller: _amountController,
      maxRequestable: max,
      netBinding: state.headroom?.figures?.isNetBinding ?? false,
      // Payroll's limit is what is left of the approved salary, not an advance cap.
      capMessage: state.isPayroll && max != null
          ? 'Up to ${formatPayrollAmount(max)} — what is left of the approved salary.'
          : null,
    );
  }
}

// ── Edit ──────────────────────────────────────────────────────────────────────

/// The edit sheet for an unresolved request: amount, reason and remarks. The
/// employee and pay period are fixed by the original record, so they are shown
/// read-only. The server re-checks a changed amount against what the record's
/// flow can pay today.
class EmergencyAdvancePayoutEditModal extends StatefulWidget {
  final EmergencyAdvancePayoutDetail details;

  const EmergencyAdvancePayoutEditModal({super.key, required this.details});

  @override
  State<EmergencyAdvancePayoutEditModal> createState() =>
      _EmergencyAdvancePayoutEditModalState();
}

class _EmergencyAdvancePayoutEditModalState
    extends State<EmergencyAdvancePayoutEditModal> {
  late final TextEditingController _amountController;
  late final TextEditingController _reasonController;
  late final TextEditingController _remarksController;

  @override
  void initState() {
    super.initState();
    final details = widget.details;
    _amountController = TextEditingController(
      text: emergencyAdvanceAmountText(details.amount),
    );
    _reasonController = TextEditingController(text: details.reason);
    _remarksController = TextEditingController(text: details.remarks);
    _amountController.addListener(_rebuild);
    _reasonController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  double? get _amount {
    final value = double.tryParse(_amountController.text.trim());
    return value != null && value > 0 ? value : null;
  }

  EmergencyAdvanceHeadroomEvaluation? get _headroom =>
      widget.details.resolution.headroom;

  /// What the server holds an edited amount to today: the advance headroom, or
  /// the salary still to be paid when payroll can pay it. Null when neither is
  /// known (the server still checks).
  double? get _max {
    final resolution = widget.details.resolution;
    final figures = resolution.headroom?.figures;
    if (figures != null) return figures.maxRequestable;
    return resolution.availableRoute == EmergencyAdvanceRoute.payroll
        ? resolution.payroll.outstanding
        : null;
  }

  bool get _valid {
    final amount = _amount;
    return amount != null &&
        _withinMax(amount, _max) &&
        _reasonController.text.trim().isNotEmpty;
  }

  void _submit() {
    final amount = _amount;
    if (amount == null || !_valid) return;
    Navigator.pop(
      context,
      EmergencyAdvanceEditResult(
        amount: amount,
        reason: _reasonController.text.trim(),
        remarks: _remarksController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final details = widget.details;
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
              icon: Icons.edit_rounded,
              title: 'Edit Emergency Request',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _fixedSummary(textTheme, details),
                  // What an advance can take now, when that is the next step.
                  if (_headroom?.figures != null) ...[
                    EmergencyAdvanceHeadroomCard(
                      evaluation: _headroom,
                      periodName: details.payPeriodName,
                      amount: _amount ?? 0,
                    ),
                    const SizedBox(height: 16),
                  ],
                  AdvanceAmountField(
                    label: 'Amount',
                    controller: _amountController,
                    maxRequestable: _max,
                    netBinding: _headroom?.figures?.isNetBinding ?? false,
                    capMessage: _headroom?.figures == null && _max != null
                        ? 'Up to ${formatPayrollAmount(_max!)} — what is left of the approved salary.'
                        : null,
                  ),
                  if (details.suggestedAmount != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Up to ${formatPayrollAmount(details.suggestedAmount!)} '
                      'when recorded'
                      '${details.amountBasisDisplay == null ? '' : ' (${details.amountBasisDisplay!.toLowerCase()})'}',
                      style: textTheme.labelLarge,
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    isRequired: true,
                    controller: _reasonController,
                    label: 'Reason',
                    hint: 'Why does the employee need the money now?',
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
                    onPressed: _valid ? _submit : null,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The employee and pay period an edit can't change.
  Widget _fixedSummary(
    TextTheme textTheme,
    EmergencyAdvancePayoutDetail details,
  ) {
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
    final employeeName = details.employee.fullName.isNotEmpty
        ? details.employee.fullName
        : details.employeeName;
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
            line('Employee', '$employeeName (${details.employeeId})'),
            line('Pay Period', details.payPeriodName),
          ],
        ),
      ),
    );
  }
}

// ── Raise a salary advance ────────────────────────────────────────────────────

/// Raises the salary advance that resolves a request whose payroll is not
/// approved. The advance is created exactly as Salary Advance Management creates
/// one — same caps, repaid in full from the request's pay period — and, unless
/// switched off, sent for approval straight away. The request then follows it:
/// approved, disbursed, resolved.
///
/// [onSubmit] makes the call and returns the reason it was refused (null on
/// success); a refusal stays in the sheet so it can be corrected.
class EmergencyAdvanceStartAdvanceModal extends StatefulWidget {
  final EmergencyAdvancePayoutDetail details;
  final Future<String?> Function({
    required double amount,
    required String remarks,
    required bool submitNow,
  })
  onSubmit;

  const EmergencyAdvanceStartAdvanceModal({
    super.key,
    required this.details,
    required this.onSubmit,
  });

  @override
  State<EmergencyAdvanceStartAdvanceModal> createState() =>
      _EmergencyAdvanceStartAdvanceModalState();
}

class _EmergencyAdvanceStartAdvanceModalState
    extends State<EmergencyAdvanceStartAdvanceModal> {
  late final TextEditingController _amountController;
  late final TextEditingController _remarksController;
  bool _submitNow = true;
  bool _submitting = false;
  String? _error;

  EmergencyAdvanceHeadroomEvaluation? get _headroom =>
      widget.details.resolution.headroom;

  /// The most the employee can take against the period now; null when the
  /// server sent no limit (the server still enforces one).
  double? get _max => _headroom?.figures?.maxRequestable;

  @override
  void initState() {
    super.initState();
    final wanted = widget.details.amount;
    final max = _max;
    _amountController = TextEditingController(
      text: emergencyAdvanceAmountText(
        max == null || wanted <= max ? wanted : max,
      ),
    );
    _remarksController = TextEditingController(text: widget.details.remarks);
    _amountController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  double? get _amount {
    final value = double.tryParse(_amountController.text.trim());
    return value != null && value > 0 ? value : null;
  }

  bool get _valid {
    final amount = _amount;
    return amount != null && _withinMax(amount, _max);
  }

  Future<void> _submit() async {
    final amount = _amount;
    if (amount == null || !_valid || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final error = await widget.onSubmit(
      amount: amount,
      remarks: _remarksController.text.trim(),
      submitNow: _submitNow,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _submitting = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final details = widget.details;
    final max = _max;
    final clamped = max != null && details.amount > max;
    final amount = _amount;
    final over = amount != null && !_withinMax(amount, max);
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
              icon: Icons.request_quote_outlined,
              title: 'Raise Salary Advance',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  OutlinedInfoCard(
                    icon: Icons.info_outline_rounded,
                    isExpanded: true,
                    message:
                        '${details.employeeName} (${details.employeeId}): '
                        'payroll for ${details.payPeriodName} is not approved, '
                        'so the ${formatPayrollAmount(details.amount)} '
                        'requested goes out as a salary advance, repaid in '
                        "full from that period's salary.",
                  ),
                  const SizedBox(height: 8),
                  EmergencyAdvanceHeadroomCard(
                    evaluation: _headroom,
                    periodName: details.payPeriodName,
                    amount: amount ?? 0,
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    label: 'Advance Amount',
                    isRequired: true,
                    controller: _amountController,
                    prefix: _amountPrefix,
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      InputFormatting.toDecimalPlaces(decimalPlaces: 2),
                    ],
                    errorText: over
                        ? 'At most ${formatPayrollAmount(max!)} can be advanced.'
                        : null,
                  ),
                  if (clamped) ...[
                    const SizedBox(height: 6),
                    Text(
                      'The request was for ${formatPayrollAmount(details.amount)}; '
                      'the most this employee can take against '
                      '${details.payPeriodName} now is '
                      '${formatPayrollAmount(max)}, so the amount was reduced.',
                      style: textTheme.labelLarge?.copyWith(
                        color: Colors.orange,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _remarksController,
                    label: 'Remarks',
                    hint: 'Optional remarks',
                    minLines: 2,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _submitNow,
                    onChanged: _submitting
                        ? null
                        : (value) => setState(() => _submitNow = value),
                    title: const Text('Submit for approval now'),
                    subtitle: Text(
                      _submitNow
                          ? 'It goes straight to the approvers. Disburse it '
                                'here once it is approved.'
                          : 'It is saved as a draft linked to this request; '
                                'submit it from here when ready.',
                      style: textTheme.labelMedium,
                    ),
                  ),
                  if (_error != null)
                    OutlinedErrorCard(
                      icon: Icons.error_outline_rounded,
                      message: _error,
                      isExpanded: true,
                    ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _valid && !_submitting ? _submit : null,
                    icon: _submitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.request_quote_outlined),
                    label: Text(
                      _submitNow ? 'Raise & Submit' : 'Raise as Draft',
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
}
