import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../../models/leaveManagement/my_encashment_request_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/my_encashment_widgets.dart';
import '../utils/my_leave_balance_widgets.dart';

/// What the form hands back: the caller does the create / update API call.
class MyEncashmentFormResult {
  final int numberOfDays;
  final String employeeComments;

  const MyEncashmentFormResult({
    required this.numberOfDays,
    required this.employeeComments,
  });
}

/// Create / edit form for a leave-encashment request.
///
/// Shows the policy and balance the request is validated against, the number of
/// days (capped at the max encashable), a live payout estimate and optional
/// remarks. Creating only produces a Draft — submitting for approval is a
/// separate action on the details page.
///
/// The summary is always fetched fresh through [loadEncashable] (the modal shows
/// a spinner / retry while it loads): the list screen's own summary follows its
/// year filter, and editing has to pass the request's id so the backend doesn't
/// count it against itself.
class MyEncashmentRequestFormModal extends StatefulWidget {
  final Future<MyEncashableModel> Function() loadEncashable;
  final MyEncashmentDetailModel? initialDetails;

  const MyEncashmentRequestFormModal.create({
    super.key,
    required this.loadEncashable,
  }) : initialDetails = null;

  const MyEncashmentRequestFormModal.edit({
    super.key,
    required this.loadEncashable,
    required MyEncashmentDetailModel this.initialDetails,
  });

  bool get isEdit => initialDetails != null;

  @override
  State<MyEncashmentRequestFormModal> createState() =>
      _MyEncashmentRequestFormModalState();
}

class _MyEncashmentRequestFormModalState
    extends State<MyEncashmentRequestFormModal> {
  final _daysController = TextEditingController();
  final _commentsController = TextEditingController();

  MyEncashableModel? _encashable;
  bool _isLoading = true;
  String? _loadError;

  /// Validation is hidden until the user has typed or tried to submit, so an
  /// untouched empty field doesn't open on an error.
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    final details = widget.initialDetails;
    if (details != null) {
      _daysController.text = formatLeaveDays(details.numberOfDaysRequested);
      _commentsController.text = details.employeeComments ?? '';
    }
    _load();
  }

  @override
  void dispose() {
    _daysController.dispose();
    _commentsController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final result = await widget.loadEncashable();
      if (!mounted) return;
      setState(() {
        _encashable = result;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.message ?? 'Failed to load encashment summary';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError =
            'Network error. Please check your connection and try again.';
      });
    }
  }

  int? get _days => int.tryParse(_daysController.text.trim());

  /// Why the entered number of days is unacceptable, or null when it's fine.
  String? _daysError(MyEncashableModel encashable) {
    final days = _days;
    if (_daysController.text.trim().isEmpty) {
      return 'Enter the number of days to encash.';
    }
    if (days == null || days < 1) return 'Enter a whole number of days.';
    final max = encashable.maxEncashableDays;
    if (days > max) {
      return max < 1
          ? 'You have no encashable days available.'
          : 'Limit exceeded! You can only request up to '
                '${formatLeaveDaysLabel(max).toLowerCase()}.';
    }
    return null;
  }

  void _submit(MyEncashableModel encashable) {
    setState(() => _showErrors = true);
    final error = _daysError(encashable);
    if (error != null) {
      CustomToast.showToast(error, type: ToastType.warning);
      return;
    }
    Navigator.pop(
      context,
      MyEncashmentFormResult(
        numberOfDays: _days!,
        employeeComments: _commentsController.text.trim(),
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
                  ? 'Edit Leave Encashment'
                  : 'Request Leave Encashment',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _buildBody()),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody() {
    final encashable = _encashable;
    if (_isLoading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      ];
    }
    if (_loadError != null || encashable == null) {
      return [
        OutlinedErrorCard(
          icon: Icons.error_outline_rounded,
          message: _loadError ?? 'Encashment summary is not available.',
          isExpanded: true,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }

    final textTheme = Theme.of(context).textTheme;
    final days = _days ?? 0;
    final error = _showErrors ? _daysError(encashable) : null;
    // A fresh request needs an eligible policy; an existing one is checked by
    // the day limit alone (the backend excludes it from its own conditions).
    final blocked = !widget.isEdit && !encashable.canEncash;

    return [
      _PolicyBalancePanel(encashable: encashable),
      if (blocked && encashable.reasons.isNotEmpty) ...[
        const SizedBox(height: 12),
        EncashmentReasonsCard(reasons: encashable.reasons),
      ],
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _daysController,
        label: 'Number of Days Requested',
        hint: 'Enter number of days',
        isRequired: true,
        enabled: !blocked,
        textInputType: TextInputType.number,
        inputFormatters: [InputFormatting.digitsOnly],
        errorText: error,
        onChanged: (_) => setState(() => _showErrors = true),
        labelTrailing: SolidColorChip(
          label:
              'Max Allowed: ${formatLeaveDaysLabel(encashable.maxEncashableDays).toLowerCase()}',
          color: AppTheme.dangerColor,
          fontSize: textTheme.labelLarge?.fontSize,
        ),
      ),
      const SizedBox(height: 16),
      _EstimatedPayoutPanel(
        total: encashable.amountFor(error == null ? days.toDouble() : 0),
        rate: encashable.salaryPerDay,
      ),
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _commentsController,
        label: 'Employee Remarks / Comments',
        hint: 'Add any specific comments or reason for your encashment request',
        minLines: 3,
        maxLines: 6,
      ),
      const SizedBox(height: 24),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: 12,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: blocked ? null : () => _submit(encashable),
            icon: Icon(
              widget.isEdit ? Icons.save_rounded : Icons.add_task_rounded,
            ),
            label: Text(widget.isEdit ? 'Save Changes' : 'Create Request'),
          ),
        ],
      ),
    ];
  }
}

/// "Current policy & balance details": usable balance, max encashable and the
/// daily rate, with the eligibility pill.
class _PolicyBalancePanel extends StatelessWidget {
  final MyEncashableModel encashable;

  const _PolicyBalancePanel({required this.encashable});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    Widget stat(String label, String value, {Color? color}) {
      return ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 200,
        ),
        child: LabelValueText(
          label: label,
          value: value,
          // labelFontSize: textTheme.labelMedium?.fontSize,
          valueStyle: textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        // child: Column(
        //   crossAxisAlignment: CrossAxisAlignment.start,
        //   spacing: 2,
        //   children: [
        //     Text(label, style: textTheme.labelMedium),
        //     Text(
        //       value,
        //       style: textTheme.bodySmall?.copyWith(
        //         color: color,
        //         fontWeight: FontWeight.bold,
        //       ),
        //     ),
        //   ],
        // ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(30),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CURRENT POLICY & BALANCE DETAILS',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              EncashmentEligibilityChip(canEncash: encashable.canEncash),
            ],
          ),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.start,
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 8,
              children: [
                stat(
                  'Usable Earned Balance',
                  formatLeaveDaysLabel(encashable.usableBalance),
                ),
                stat(
                  'Max Encashable',
                  formatLeaveDaysLabel(encashable.maxEncashableDays),
                  color: Colors.blue,
                ),
                stat(
                  'Daily Rate',
                  formatEncashmentAmount(encashable.salaryPerDay),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EstimatedPayoutPanel extends StatelessWidget {
  final double total;
  final double rate;

  const _EstimatedPayoutPanel({required this.total, required this.rate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text('Estimated Encashment Payout', style: textTheme.labelLarge),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.blueGrey.withAlpha(30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerColor.withAlpha(90)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text('Estimated Total:', style: textTheme.labelLarge),
              ),
              Text(
                formatEncashmentAmount(total),
                style: textTheme.bodyMedium?.copyWith(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Text(
          'Valued at ${formatEncashmentAmount(rate)} / day. '
          'Subject to final review and tax deductions.',
          style: textTheme.labelMedium,
        ),
      ],
    );
  }
}
