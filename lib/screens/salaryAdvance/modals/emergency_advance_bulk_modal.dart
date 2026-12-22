import 'package:nexora/theme/readable_accent.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../providers/salaryAdvanceProviders/emergency_advance_bulk_provider.dart';
import '../../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/sections/payroll_breakdown_view.dart'
    show formatPayrollAmount;
import '../utils/emergency_advance_payout_widgets.dart';
import 'emergency_advance_payout_form_modal.dart'
    show EmergencyAdvanceOverCapConfirmation;

/// Records emergency requests for several employees and pay periods at once,
/// for one company and one shared reason.
///
/// Two steps, so what is recorded is what was shown: **Check** asks the server
/// what every line would become (its route, the suggested amount and predicted
/// maximum, warnings, or why it cannot be recorded) and saves nothing; **Record**
/// then saves all lines or none. An amount above a line's predicted maximum
/// needs its own confirmation, as on the single form. Any edit after a check
/// asks for a new check. Pops the [EmergencyAdvanceBulkResult].
class EmergencyAdvanceBulkModal extends StatelessWidget {
  final int companyId;
  final String companyName;

  const EmergencyAdvanceBulkModal({
    super.key,
    required this.companyId,
    this.companyName = '',
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => EmergencyAdvanceBulkProvider(
        repository: context.read<EmergencyAdvancePayoutRepository>(),
        companyId: companyId,
      )..loadEmployees(),
      child: _BulkForm(companyName: companyName),
    );
  }
}

class _BulkForm extends StatefulWidget {
  final String companyName;

  const _BulkForm({required this.companyName});

  @override
  State<_BulkForm> createState() => _BulkFormState();
}

class _BulkFormState extends State<_BulkForm> {
  final _reasonController = TextEditingController();

  EmergencyAdvanceBulkProvider get _provider =>
      context.read<EmergencyAdvanceBulkProvider>();

  @override
  void initState() {
    super.initState();
    _reasonController.addListener(
      () => _provider.setReason(_reasonController.text),
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    final result = await _provider.record();
    if (result == null || !mounted) return;
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmergencyAdvanceBulkProvider>();
    final theme = Theme.of(context);
    final lines = provider.lines;
    final repeated = provider.repeatedLines;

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
              icon: Icons.playlist_add_rounded,
              title: 'Record Several Requests',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (widget.companyName.isNotEmpty) ...[
                    Text(widget.companyName, style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                  ],
                  CustomTextFormField(
                    isRequired: true,
                    controller: _reasonController,
                    label: 'Reason',
                    hint: 'Why do these employees need the money now?',
                    minLines: 2,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Every line is recorded with this reason. Recording moves '
                    'no money; each request stays Unresolved until it is paid '
                    'from payroll or by a salary advance.',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 16),

                  for (var i = 0; i < lines.length; i++) ...[
                    _BulkLineCard(
                      key: ValueKey(lines[i].key),
                      number: i + 1,
                      line: lines[i],
                      repeatsLine: repeated[lines[i].key],
                      provider: provider,
                    ),
                    const SizedBox(height: 12),
                  ],

                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: provider.canAddLine ? provider.addLine : null,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add another'),
                    ),
                  ),
                  const SizedBox(height: 8),

                  ..._summary(context, provider),

                  if (provider.checkError != null)
                    OutlinedErrorCard(
                      icon: Icons.error_outline_rounded,
                      message: provider.checkError,
                      isExpanded: true,
                    ),
                  if (provider.submitError != null)
                    OutlinedErrorCard(
                      icon: Icons.error_outline_rounded,
                      title: 'Nothing was recorded',
                      message: provider.submitError,
                      isExpanded: true,
                    ),
                  const SizedBox(height: 8),

                  OutlinedButton.icon(
                    onPressed: provider.canCheck ? provider.check : null,
                    icon: provider.isChecking
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.fact_check_outlined),
                    label: Text(
                      provider.isChecked ? 'Check Again' : 'Check Requests',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: provider.canRecord ? _record : null,
                    icon: provider.isRecording
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(
                      provider.readyCount > 1
                          ? 'Record ${provider.readyCount} Requests'
                          : 'Record Request',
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

  /// What the check found, as a count and the total, or what is still needed.
  List<Widget> _summary(
    BuildContext context,
    EmergencyAdvanceBulkProvider provider,
  ) {
    final theme = Theme.of(context);
    if (provider.readyCount == 0) {
      return [
        Text(
          'Pick an employee and a pay period on a line to begin.',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
      ];
    }
    if (!provider.isChecked) {
      return [
        OutlinedInfoCard(
          icon: Icons.info_outline_rounded,
          isExpanded: true,
          message: provider.isChecking
              ? 'Checking the requests…'
              : 'Check the requests to see each one\'s route, predicted '
                    'maximum and any problem before recording.',
        ),
      ];
    }
    final blocked = provider.blockedCount;
    final unconfirmed = provider.unconfirmedCount;
    final problems = [
      if (blocked > 0) '$blocked cannot be recorded',
      if (unconfirmed > 0)
        '$unconfirmed above the predicted maximum need confirming',
    ];
    return [
      OutlinedInfoCard(
        icon: problems.isEmpty
            ? Icons.check_circle_outline_rounded
            : Icons.warning_amber_rounded,
        color: problems.isEmpty ? Colors.green : Colors.orange,
        isExpanded: true,
        message: problems.isEmpty
            ? '${provider.readyCount} request'
                  '${provider.readyCount == 1 ? '' : 's'} ready to record, '
                  '${formatPayrollAmount(provider.total)} in all.'
            : '${problems.join('; ')}.',
      ),
    ];
  }
}

/// One line: employee, pay period, amount and remarks — and after a check, what
/// the server made of it.
class _BulkLineCard extends StatefulWidget {
  final int number;
  final EmergencyAdvanceBulkLine line;
  final int? repeatsLine;
  final EmergencyAdvanceBulkProvider provider;

  const _BulkLineCard({
    super.key,
    required this.number,
    required this.line,
    required this.repeatsLine,
    required this.provider,
  });

  @override
  State<_BulkLineCard> createState() => _BulkLineCardState();
}

class _BulkLineCardState extends State<_BulkLineCard> {
  final _amountController = TextEditingController();
  final _remarksController = TextEditingController();
  final _employeeSearch = TextEditingController();
  final _periodSearch = TextEditingController();
  Timer? _employeeDebounce;
  Timer? _periodDebounce;

  EmergencyAdvanceBulkProvider get _provider => widget.provider;
  EmergencyAdvanceBulkLine get _line => widget.line;

  @override
  void initState() {
    super.initState();
    _amountController.text = _line.amount;
    _remarksController.text = _line.remarks;
    _amountController.addListener(
      () => _provider.setAmount(_line.key, _amountController.text),
    );
    _remarksController.addListener(
      () => _provider.setRemarks(_line.key, _remarksController.text),
    );
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side searches are driven by listening on the controllers.
    _employeeSearch.addListener(() {
      _employeeDebounce?.cancel();
      _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _provider.searchEmployees(_employeeSearch.text);
      });
    });
    _periodSearch.addListener(() {
      _periodDebounce?.cancel();
      _periodDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _provider.searchPeriods(_line.key, _periodSearch.text);
      });
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _remarksController.dispose();
    _employeeSearch.dispose();
    _periodSearch.dispose();
    _employeeDebounce?.cancel();
    _periodDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = _line;
    final provider = _provider;
    final preview = line.preview;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: line.error != null || (preview?.isBlocked ?? false)
                ? Colors.red
                : theme.dividerColor,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Request ${widget.number}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove request ${widget.number}',
                visualDensity: VisualDensity.compact,
                onPressed: () => provider.removeLine(line.key),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),

          EntityFilterDropdown<EmergencyAdvanceEmployeeOption>(
            isDense: true,
            isRequired: true,
            label: 'Employee',
            icon: Icons.badge_outlined,
            defaultValue: 'Select Employee',
            items: provider.employees,
            displayText: (employee) => employee.displayName,
            idOf: (employee) => employee.employeeId,
            selectedId: line.employeeId,
            searchController: _employeeSearch,
            isLoading: provider.employeesLoading,
            hasMore: provider.employeesHasMore,
            isLoadingMore: provider.employeesLoadingMore,
            onLoadMore: provider.loadMoreEmployees,
            onChanged: (id) {
              _employeeSearch.clear();
              provider.setEmployee(line.key, id as String?);
            },
          ),

          if (line.employeeId != null)
            EntityFilterDropdown<EmergencyAdvancePayPeriodOption>(
              isDense: true,
              isRequired: true,
              label: 'Pay Period',
              icon: Icons.calendar_month_outlined,
              defaultValue: 'Select the salary this is against',
              items: line.periods.items,
              displayText: (period) => period.displayName,
              idOf: (period) => period.id,
              selectedId: line.payPeriodId,
              searchController: _periodSearch,
              isLoading: line.periodsLoading,
              hasMore: line.periods.hasMore,
              isLoadingMore: line.periods.isLoadingMore,
              onLoadMore: () => provider.loadMorePeriods(line.key),
              onChanged: (id) {
                _periodSearch.clear();
                provider.setPeriod(line.key, id as int?);
              },
            ),

          if (widget.repeatsLine != null)
            OutlinedErrorCard(
              icon: Icons.error_outline_rounded,
              message:
                  'Repeats request ${widget.repeatsLine}: one employee and '
                  'pay period can be recorded once.',
              isExpanded: true,
            ),

          if (line.isReady) ...[
            CustomTextFormField(
              isDense: true,
              controller: _amountController,
              label: 'Amount',
              hint: preview?.suggestedAmount != null
                  ? 'Suggested ${formatPayrollAmount(preview!.suggestedAmount!)}'
                  : 'Leave empty for the suggested amount',
              prefix: const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Text('৳'),
              ),
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [InputFormatting.toDecimalPlaces()],
            ),
            CustomTextFormField(
              isDense: true,
              controller: _remarksController,
              label: 'Remarks',
              hint: 'Optional',
            ),
          ],

          if (line.error != null)
            OutlinedErrorCard(
              icon: Icons.error_outline_rounded,
              message: line.error,
              isExpanded: true,
            ),
          if (preview != null) _result(context, preview),
        ],
      ),
    );
  }

  /// What the check made of the line.
  Widget _result(BuildContext context, EmergencyAdvanceBulkPreviewRow preview) {
    final theme = Theme.of(context);
    final line = _line;
    if (preview.isBlocked) {
      return OutlinedErrorCard(
        icon: Icons.block_rounded,
        title: 'Cannot be recorded',
        message: preview.blockedReason,
        isExpanded: true,
      );
    }
    final route = preview.route;
    final cap = preview.cap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (route != null)
              GenericChip(
                label:
                    'Resolves through ${emergencyAdvanceRouteLabel(route).toLowerCase()}',
                color: readableAccent(context, emergencyAdvanceRouteColor(route)),
                fontSize: theme.textTheme.labelLarge?.fontSize,
              ),
            if (cap != null)
              GenericChip(
                label: 'Predicted max ${formatPayrollAmount(cap)}',
                color: Colors.blueGrey,
                fontSize: theme.textTheme.labelLarge?.fontSize,
              ),
          ],
        ),
        if (preview.adoptAdvance != null)
          Text(
            'Takes over salary advance #${preview.adoptAdvance!.id} '
            '(${preview.adoptAdvance!.statusDisplay.toLowerCase()}); it is '
            'approved straight away and set to the recorded amount.',
            style: theme.textTheme.labelLarge,
          ),
        if (preview.recoveryPeriodName != null && route == 'ADVANCE')
          Text(
            'Recovered from ${preview.recoveryPeriodName}.',
            style: theme.textTheme.labelLarge,
          ),
        for (final warning in preview.warnings)
          OutlinedInfoCard(
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
            isExpanded: true,
            message: warning,
          ),
        if (preview.isOverCap)
          EmergencyAdvanceOverCapConfirmation(
            excess: preview.overCap,
            cap: cap ?? 0,
            isPayroll: route == 'PAYROLL',
            confirmed: line.acknowledgeOverCap,
            onChanged: (value) => _provider.setAcknowledge(line.key, value),
          ),
      ],
    );
  }
}
