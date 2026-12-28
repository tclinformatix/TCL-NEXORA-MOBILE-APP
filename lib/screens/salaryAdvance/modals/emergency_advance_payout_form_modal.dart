import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../models/salaryAdvance/my_early_payout_models.dart';
import '../../../providers/salaryAdvanceProviders/emergency_advance_payout_form_provider.dart';
import '../../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../theme/readable_accent.dart';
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

  /// The amount is above what the record's flow is predicted to pay and the
  /// user confirmed keeping it.
  final bool acknowledgeOverCap;

  /// The pay period the record moves to; null when it stays where it is.
  final int? payPeriodId;

  const EmergencyAdvanceEditResult({
    this.payPeriodId,
    required this.amount,
    required this.reason,
    required this.remarks,
    this.acknowledgeOverCap = false,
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

/// The "above the predicted maximum" notice and its confirmation. An emergency
/// may be recorded for more than the system predicts can be paid; payroll then
/// recovers the excess and carries forward what does not fit, so the user has to
/// say they mean it.
class EmergencyAdvanceOverCapConfirmation extends StatelessWidget {
  final double excess;
  final double cap;
  final bool isPayroll;
  final bool confirmed;
  final ValueChanged<bool> onChanged;

  const EmergencyAdvanceOverCapConfirmation({super.key, 
    required this.excess,
    required this.cap,
    required this.isPayroll,
    required this.confirmed,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedInfoCard(
          icon: Icons.warning_amber_rounded,
          color: Colors.orange,
          isExpanded: true,
          message:
              '${formatPayrollAmount(excess)} above the '
              '${formatPayrollAmount(cap)} the system predicts '
              '${isPayroll ? 'is left of the salary' : 'can be advanced'}. '
              'Payroll recovers the excess and carries forward what does not '
              'fit.',
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: confirmed,
          onChanged: (value) => onChanged(value ?? false),
          title: const Text('Record this amount anyway'),
        ),
      ],
    );
  }
}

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

  /// The user confirmed recording an amount above the predicted maximum.
  bool _acknowledgedOverCap = false;

  Future<void> _onCompanyChanged(int? id) async {
    _amountController.clear();
    _acknowledgedOverCap = false;
    _employeeSearchController.clear();
    _periodSearchController.clear();
    await _provider.selectCompany(id);
  }

  Future<void> _onEmployeeChanged(String? id) async {
    _amountController.clear();
    _acknowledgedOverCap = false;
    _periodSearchController.clear();
    _employeeSearchController.clear();
    await _provider.selectEmployee(id);
  }

  Future<void> _onPeriodChanged(int? id) async {
    final provider = _provider;
    _amountController.clear();
    _acknowledgedOverCap = false;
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

  bool _canSubmit(EmergencyAdvancePayoutFormProvider provider) {
    final state = provider.creationState;
    return !provider.isSubmitting &&
        provider.stateStatus == DataUiStatus.loaded &&
        state != null &&
        _reasonController.text.trim().isNotEmpty &&
        _recordable(state, _amount, _acknowledgedOverCap);
  }

  Future<void> _submit() async {
    final provider = _provider;
    final amount = _amount;
    if (amount == null || !_canSubmit(provider)) return;
    final record = await provider.submit(
      amount: amount,
      reason: _reasonController.text.trim(),
      remarks: _remarksController.text.trim(),
      acknowledgeOverCap:
          _acknowledgedOverCap &&
          (provider.creationState?.overCapBy(amount) ?? 0) > 0,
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
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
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
                    _periodDropdown(
                      provider,
                      items: provider.periods,
                      searchController: _periodSearchController,
                      onChanged: _onPeriodChanged,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (provider.periodId != null)
                    ..._periodStateSection(
                      context,
                      provider,
                      amountController: _amountController,
                      amount: _amount,
                      acknowledgedOverCap: _acknowledgedOverCap,
                      onAcknowledge: (value) =>
                          setState(() => _acknowledgedOverCap = value),
                      blockedTitle: 'Nothing can be recorded for this period',
                      onOpenExisting: (id) => Navigator.pop(
                        context,
                        EmergencyAdvanceCreateResult.openExisting(id),
                      ),
                    ),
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
}

// ── Shared by the create and edit sheets ─────────────────────────────────────

/// A record taking over an open advance cannot be for less than that advance has
/// already paid out.
bool _belowPaidOut(EmergencyAdvanceCreationState state, double? amount) {
  final adopt = state.adoptAdvance;
  return amount != null &&
      state.isAdvance &&
      adopt != null &&
      amount < adopt.disbursedAmount - 0.005;
}

/// Whether [amount] can be recorded against [state]: above the predicted maximum
/// is allowed once the user confirms it.
bool _recordable(
  EmergencyAdvanceCreationState state,
  double? amount,
  bool acknowledgedOverCap,
) =>
    !state.isBlocked &&
    amount != null &&
    !_belowPaidOut(state, amount) &&
    (state.overCapBy(amount) == 0 || acknowledgedOverCap);

Widget _periodDropdown(
  EmergencyAdvancePayoutFormProvider provider, {
  required List<EmergencyAdvancePayPeriodOption> items,
  required TextEditingController searchController,
  required ValueChanged<int?> onChanged,
}) {
  return EntityFilterDropdown<EmergencyAdvancePayPeriodOption>(
    isRequired: true,
    label: 'Pay Period',
    icon: Icons.calendar_month_outlined,
    defaultValue: 'Select the salary this is against',
    items: items,
    displayText: (period) => period.displayName,
    idOf: (period) => period.id,
    selectedId: provider.periodId,
    searchController: searchController,
    isLoading: provider.periodsLoading,
    hasMore: provider.periodsHasMore,
    isLoadingMore: provider.periodsLoadingMore,
    onLoadMore: provider.loadMorePeriods,
    onChanged: (id) => onChanged(id as int?),
  );
}

/// What the period allows: the route and payroll position, the card that says
/// what that route can pay, and the amount — or why nothing can be recorded.
List<Widget> _periodStateSection(
  BuildContext context,
  EmergencyAdvancePayoutFormProvider provider, {
  required TextEditingController amountController,
  required double? amount,
  required bool acknowledgedOverCap,
  required ValueChanged<bool> onAcknowledge,
  required String blockedTitle,
  ValueChanged<int>? onOpenExisting,
}) {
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
      final existing = state.existingRecordId;
      return [
        _routeChips(context, state),
        const SizedBox(height: 12),
        if (state.isBlocked) ...[
          OutlinedErrorCard(
            icon: Icons.block_rounded,
            title: blockedTitle,
            message:
                state.blockedReason ??
                'Nothing can be recorded for this employee and pay period.',
            isExpanded: true,
          ),
          if (existing != null && onOpenExisting != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => onOpenExisting(existing),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text('Open record #$existing'),
              ),
            ),
          const SizedBox(height: 16),
        ] else ...[
          if (state.isPayroll)
            EmergencyAdvancePayableCard(
              payroll: state.payroll,
              periodName: state.payPeriodName,
              amount: amount ?? 0,
              warnings: state.warnings,
            )
          else
            EmergencyAdvanceHeadroomCard(
              evaluation: state.headroom,
              periodName: state.payPeriodName,
              amount: amount ?? 0,
            ),
          const SizedBox(height: 16),
          _recordAmountField(
            context,
            state,
            controller: amountController,
            amount: amount,
            acknowledgedOverCap: acknowledgedOverCap,
            onAcknowledge: onAcknowledge,
          ),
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
Widget _routeChips(
  BuildContext context,
  EmergencyAdvanceCreationState state,
) {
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
          color: readableAccent(context, emergencyAdvanceRouteColor(route)),
        ),
    ],
  );
}

/// The Create Salary Advance form's amount field: typed, or set with the slider
/// and quick picks once the route's limit is known.
Widget _recordAmountField(
  BuildContext context,
  EmergencyAdvanceCreationState state, {
  required TextEditingController controller,
  required double? amount,
  required bool acknowledgedOverCap,
  required ValueChanged<bool> onAcknowledge,
}) {
  final max = state.maxAmount;
  final excess = amount == null ? 0.0 : state.overCapBy(amount);
  final adopt = state.adoptAdvance;
  final textTheme = Theme.of(context).textTheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      if (adopt != null && state.isAdvance)
        OutlinedInfoCard(
          icon: Icons.link_rounded,
          isExpanded: true,
          message:
              'Salary advance #${adopt.id} '
              '(${adopt.statusDisplay.toLowerCase()}) is already open for '
              'this period. Recording this takes it over: it is linked here, '
              'approved straight away and set to the recorded amount.',
        ),
      // An advance the employee applied for is what they asked for, so the
      // amount starts from it rather than from the predicted maximum.
      if (state.suggestedFrom == 'ADVANCE' && max != null)
        Text(
          'Starts from the advance the employee applied for. The predicted '
          'maximum is ${formatPayrollAmount(max)}.',
          style: textTheme.labelLarge,
        ),
      AdvanceAmountField(
        label: 'Amount Needed',
        controller: controller,
        maxRequestable: max,
        netBinding: state.headroom?.figures?.isNetBinding ?? false,
        // The predicted maximum is not a ceiling for an emergency: above it
        // the amount is confirmed below instead of being refused.
        allowOver: true,
      ),
      if (_belowPaidOut(state, amount))
        OutlinedErrorCard(
          icon: Icons.error_outline_rounded,
          message:
              'Salary advance #${adopt!.id} has already paid out '
              '${formatPayrollAmount(adopt.disbursedAmount)}; record at least '
              'that.',
          isExpanded: true,
        ),
      if (excess > 0)
        EmergencyAdvanceOverCapConfirmation(
          excess: excess,
          cap: max!,
          isPayroll: state.isPayroll,
          confirmed: acknowledgedOverCap,
          onChanged: onAcknowledge,
        ),
    ],
  );
}

// ── Edit ──────────────────────────────────────────────────────────────────────

/// The edit sheet for an unresolved request: pay period, amount, reason and
/// remarks. The employee is fixed by the original record.
///
/// While the record stays in its period the amount is measured against what the
/// record's own resolution says can be paid. Moved to another one, it is checked
/// like a new request there: the sheet shows what that period allows, starts the
/// amount from its suggestion and refuses a blocked period. The server re-checks
/// either way.
class EmergencyAdvancePayoutEditModal extends StatelessWidget {
  final EmergencyAdvancePayoutDetail details;

  const EmergencyAdvancePayoutEditModal({super.key, required this.details});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => EmergencyAdvancePayoutFormProvider.edit(
        repository: context.read<EmergencyAdvancePayoutRepository>(),
        companyId: details.companyId,
        employeeId: details.employeeId,
        recordId: details.id,
        payPeriodId: details.payPeriodId,
      )..loadPeriods(),
      child: _EditForm(details: details),
    );
  }
}

class _EditForm extends StatefulWidget {
  final EmergencyAdvancePayoutDetail details;

  const _EditForm({required this.details});

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  final _periodSearchController = TextEditingController();
  Timer? _periodSearchDebounce;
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
    _periodSearchController.addListener(_onPeriodSearchChanged);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _periodSearchController.dispose();
    _periodSearchDebounce?.cancel();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onPeriodSearchChanged() {
    _periodSearchDebounce?.cancel();
    _periodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmergencyAdvancePayoutFormProvider>().searchPeriods(
        _periodSearchController.text,
      );
    });
  }

  /// Another period starts the amount from what it suggests; coming back
  /// restores the record's own.
  Future<void> _onPeriodChanged(int? id) async {
    final provider = context.read<EmergencyAdvancePayoutFormProvider>();
    final details = widget.details;
    final target = id ?? details.payPeriodId;
    if (target == provider.periodId) return;
    final own = target == details.payPeriodId;
    _amountController.text = own
        ? emergencyAdvanceAmountText(details.amount)
        : '';
    _acknowledgedOverCap = own && details.overCapAcknowledged;
    _periodSearchController.clear();
    await provider.selectPeriod(target);
    // A newer pick may have landed while this one loaded.
    if (own || !mounted || provider.periodId != target) return;
    _amountController.text = emergencyAdvanceAmountText(
      provider.creationState?.suggestedAmount,
    );
  }

  /// The loaded periods, with the record's own put first when they lack it (it
  /// may be on another page, or closed to new requests).
  List<EmergencyAdvancePayPeriodOption> _periods(
    EmergencyAdvancePayoutFormProvider provider,
  ) {
    final details = widget.details;
    if (provider.periods.any((p) => p.id == details.payPeriodId)) {
      return provider.periods;
    }
    return [
      EmergencyAdvancePayPeriodOption(
        id: details.payPeriodId,
        periodName: details.payPeriodName,
      ),
      ...provider.periods,
    ];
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

  /// A record already confirmed above the maximum keeps that confirmation.
  late bool _acknowledgedOverCap = widget.details.overCapAcknowledged;

  bool get _isOver {
    final amount = _amount;
    return amount != null && !_withinMax(amount, _max);
  }

  bool _moved(EmergencyAdvancePayoutFormProvider provider) =>
      provider.periodId != widget.details.payPeriodId;

  bool _valid(EmergencyAdvancePayoutFormProvider provider) {
    final amount = _amount;
    if (amount == null || _reasonController.text.trim().isEmpty) return false;
    if (!_moved(provider)) return !_isOver || _acknowledgedOverCap;
    final state = provider.creationState;
    return provider.stateStatus == DataUiStatus.loaded &&
        state != null &&
        _recordable(state, amount, _acknowledgedOverCap);
  }

  void _submit() {
    final provider = context.read<EmergencyAdvancePayoutFormProvider>();
    final amount = _amount;
    if (amount == null || !_valid(provider)) return;
    final moved = _moved(provider);
    final over = moved
        ? (provider.creationState?.overCapBy(amount) ?? 0) > 0
        : _isOver;
    Navigator.pop(
      context,
      EmergencyAdvanceEditResult(
        payPeriodId: moved ? provider.periodId : null,
        amount: amount,
        reason: _reasonController.text.trim(),
        remarks: _remarksController.text.trim(),
        acknowledgeOverCap: over && _acknowledgedOverCap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final details = widget.details;
    final provider = context.watch<EmergencyAdvancePayoutFormProvider>();
    final moved = _moved(provider);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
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
                  _periodDropdown(
                    provider,
                    items: _periods(provider),
                    searchController: _periodSearchController,
                    onChanged: _onPeriodChanged,
                  ),
                  const SizedBox(height: 16),
                  if (moved) ...[
                    OutlinedInfoCard(
                      icon: Icons.swap_horiz_rounded,
                      isExpanded: true,
                      message:
                          'Moving from ${details.payPeriodName} — the amount '
                          'now starts from what can be paid for the new period.',
                    ),
                    const SizedBox(height: 12),
                    ..._periodStateSection(
                      context,
                      provider,
                      amountController: _amountController,
                      amount: _amount,
                      acknowledgedOverCap: _acknowledgedOverCap,
                      onAcknowledge: (value) =>
                          setState(() => _acknowledgedOverCap = value),
                      blockedTitle: 'The record cannot be moved to this period',
                    ),
                  ],
                  // What an advance can take now, when that is the next step.
                  if (!moved && _headroom?.figures != null) ...[
                    EmergencyAdvanceHeadroomCard(
                      evaluation: _headroom,
                      periodName: details.payPeriodName,
                      amount: _amount ?? 0,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!moved)
                    AdvanceAmountField(
                      label: 'Amount',
                      controller: _amountController,
                      maxRequestable: _max,
                      netBinding: _headroom?.figures?.isNetBinding ?? false,
                      allowOver: true,
                    ),
                  if (!moved && _isOver && _max != null)
                    EmergencyAdvanceOverCapConfirmation(
                      excess: (_amount ?? 0) - _max!,
                      cap: _max!,
                      isPayroll: _headroom?.figures == null,
                      confirmed: _acknowledgedOverCap,
                      onChanged: (value) =>
                          setState(() => _acknowledgedOverCap = value),
                    ),
                  if (!moved && details.suggestedAmount != null) ...[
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
                    onPressed: _valid(provider) ? _submit : null,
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

  /// The employee, which an edit can't change.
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
          children: [line('Employee', '$employeeName (${details.employeeId})')],
        ),
      ),
    );
  }
}

// ── Raise a salary advance ────────────────────────────────────────────────────

/// Raises the salary advance that resolves a request whose payroll is not
/// approved. The advance is created exactly as Salary Advance Management creates
/// one — same caps, repaid in full from the request's pay period (or the first
/// later one that can still take a deduction) — and approved as it is raised:
/// an emergency skips the approval workflow. The request then follows it:
/// disbursed, resolved.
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
  bool _submitting = false;
  String? _error;

  EmergencyAdvanceHeadroomEvaluation? get _headroom =>
      widget.details.resolution.headroom;

  /// The most the employee can take against the period now; null when the
  /// server sent no limit, or when the record's amount was confirmed above it
  /// (the server then skips the cap).
  double? get _max => widget.details.overCapAcknowledged
      ? null
      : _headroom?.figures?.maxRequestable;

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
      // Nothing is submitted any more; kept for the call's shape.
      submitNow: false,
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
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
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
                  // An emergency skips the approval workflow: the advance is
                  // approved as it is raised, ready to disburse.
                  Text(
                    'It is approved as soon as it is raised. Disburse it here '
                    'to pay the employee and finish the request.',
                    style: textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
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
                    label: const Text('Raise Advance'),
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
