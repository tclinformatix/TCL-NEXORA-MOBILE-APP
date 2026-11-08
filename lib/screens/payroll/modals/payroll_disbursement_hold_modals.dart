import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../providers/payrollProviders/payroll_holds_provider.dart';
import '../../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../payroll_holds_panel.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';

/// What the hold form asks for: why, and the reason that will be shown to
/// whoever releases the hold, often weeks later.
class PayrollHoldRequest {
  final String category;
  final String reason;

  const PayrollHoldRequest({required this.category, required this.reason});
}

/// The reasons the server offers, used if its list could not be read. The
/// server still validates the one it is sent.
const List<PayrollHoldCategory> payrollHoldCategoryFallback = [
  PayrollHoldCategory(value: 'DISCIPLINARY', label: 'Disciplinary action'),
  PayrollHoldCategory(value: 'CLEARANCE_PENDING', label: 'Clearance pending'),
  PayrollHoldCategory(value: 'DOCUMENTATION', label: 'Documentation pending'),
  PayrollHoldCategory(value: 'ABSCONDING', label: 'Absconding / unreachable'),
  PayrollHoldCategory(value: 'INVESTIGATION', label: 'Under investigation'),
  PayrollHoldCategory(value: 'OTHER', label: 'Other'),
];

/// Puts one or more salaries on hold. The salary is still calculated and owed;
/// it simply cannot be paid — by this page, a bank advice or an early-payout
/// request — until the hold is released. The sheet only gathers the answer
/// (`Navigator.pop`); the caller places the hold.
class PayrollHoldSalarySheet extends StatefulWidget {
  final List<PayrollDisbursementRecord> rows;
  final List<PayrollHoldCategory> categories;

  const PayrollHoldSalarySheet({
    super.key,
    required this.rows,
    required this.categories,
  });

  @override
  State<PayrollHoldSalarySheet> createState() => _PayrollHoldSalarySheetState();
}

class _PayrollHoldSalarySheetState extends State<PayrollHoldSalarySheet> {
  final _reason = TextEditingController();
  late String _category;

  List<PayrollHoldCategory> get _categories => widget.categories.isEmpty
      ? payrollHoldCategoryFallback
      : widget.categories;

  @override
  void initState() {
    super.initState();
    _category = _categories.any((c) => c.value == 'CLEARANCE_PENDING')
        ? 'CLEARANCE_PENDING'
        : _categories.first.value;
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      CustomToast.showToast(
        'A reason is required — whoever releases the hold needs it.',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(
      context,
      PayrollHoldRequest(category: _category, reason: reason),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.rows.fold<double>(0, (sum, r) => sum + r.outstanding);
    final count = widget.rows.length;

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
              icon: Icons.front_hand_outlined,
              title: 'Hold Salary',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  PayrollNote(
                    icon: Icons.front_hand_outlined,
                    color: Colors.orange,
                    text:
                        '${payrollMoney(total)} will not be payable until the '
                        'hold is released. The salary stays calculated and owed.',
                  ),
                  const SizedBox(height: 12),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 160),
                    decoration: ShapeDecoration(
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: theme.dividerColor),
                      ),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: widget.rows.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final row = widget.rows[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${row.employeeId}  ${row.employeeFullName}',
                                  style: theme.textTheme.labelLarge,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                payrollMoney(row.outstanding),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  EntityFilterDropdown<PayrollHoldCategory>(
                    label: 'Why',
                    icon: Icons.help_outline_rounded,
                    isRequired: true,
                    defaultValue: 'Select a reason',
                    items: _categories,
                    displayText: (c) => c.label,
                    idOf: (c) => c.value,
                    selectedId: _category,
                    onChanged: (id) {
                      if (id != null) setState(() => _category = id as String);
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _reason,
                    label: 'Reason',
                    isRequired: true,
                    hint: 'What must happen before this salary can be paid?',
                    minLines: 3,
                    maxLines: 5,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Shown to whoever releases the hold, and kept in the '
                      'audit trail.',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _reason.text.trim().isEmpty ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade400,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.front_hand_outlined),
                    label: Text('Hold $count salar${count == 1 ? 'y' : 'ies'}'),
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

/// Every salary hold in a company, across runs — what is stopped now, and what
/// was stopped and released before. Release is a selection mode, like the run's
/// On Hold tab, because it is the same list.
///
/// Owns its [PayrollHoldsProvider] (nothing else shares its page, filter or
/// ticks); [onChanged] tells the queue that a release moved its totals.
class PayrollHoldRegisterSheet extends StatefulWidget {
  final int companyId;
  final String companyName;
  final bool canRelease;
  final VoidCallback? onChanged;

  const PayrollHoldRegisterSheet({
    super.key,
    required this.companyId,
    required this.companyName,
    required this.canRelease,
    this.onChanged,
  });

  @override
  State<PayrollHoldRegisterSheet> createState() =>
      _PayrollHoldRegisterSheetState();
}

class _PayrollHoldRegisterSheetState extends State<PayrollHoldRegisterSheet> {
  late final PayrollHoldsProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = PayrollHoldsProvider(
      repository: context.read<PayrollDisbursementRepository>(),
      companyId: widget.companyId,
      canRelease: widget.canRelease,
      status: PayrollHoldStatus.active,
      onChanged: widget.onChanged,
    );
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PayrollHoldsProvider>.value(
      value: _provider,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: CustomScrollView(
            physics: const NeverScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: ModalHeaderSliverAppBar(
                  icon: Icons.front_hand_outlined,
                  title: 'Salary Hold Register',
                  onClose: () => Navigator.pop(context),
                ),
              ),
              SliverFillRemaining(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(
                        widget.companyName,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    const Expanded(
                      child: PayrollHoldsPanel(
                        showRun: true,
                        header: PayrollHoldStatusChips(),
                        emptyMessage:
                            'No salary is on hold in this company. A hold '
                            'placed on any run shows here.',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
