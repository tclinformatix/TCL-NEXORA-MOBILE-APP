import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/messFooding/mess_fooding_common_models.dart';
import '../../../models/messFooding/mess_fooding_entry_models.dart';
import '../../../models/messFooding/mess_fooding_header_models.dart';
import '../../../providers/messFoodingProviders/mess_fooding_collection_form_provider.dart';
import '../../../repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/mess_fooding_utils.dart';

/// Where an entry (a disbursement or a collection) is being written: the header
/// and its pay period, which bound the dates it may carry.
class MessFoodingEntryContext {
  final int headerId;
  final String title;
  final String companyName;
  final MessFoodingPayPeriodModel? payPeriod;

  const MessFoodingEntryContext({
    required this.headerId,
    required this.title,
    required this.companyName,
    required this.payPeriod,
  });

  factory MessFoodingEntryContext.of(MessFoodingHeaderDetailModel header) {
    return MessFoodingEntryContext(
      headerId: header.id,
      title: header.title,
      companyName: header.companyName,
      payPeriod: header.payPeriod,
    );
  }

  /// Entries can only be written to an open pay period; say so up front rather
  /// than let the user fill the form in and hit a 400.
  bool get periodIsOpen => payPeriod?.isOpen ?? true;
}

/// The header an entry belongs to, and the period its date must fall in.
class _EntryContextCard extends StatelessWidget {
  final MessFoodingEntryContext entryContext;

  const _EntryContextCard({required this.entryContext});

  @override
  Widget build(BuildContext context) {
    final period = entryContext.payPeriod;
    return InfoCardDetailed(
      icon: Icons.restaurant_rounded,
      color: AppTheme.secondaryColor,
      title: entryContext.title,
      subtitle: entryContext.companyName.isEmpty
          ? null
          : entryContext.companyName,
      rows: [
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Pay Period',
          value: period?.periodName ?? '—',
        ),
        InfoRow(
          icon: Icons.date_range_outlined,
          label: 'Dates Allowed',
          value: messFoodingPeriodRange(period?.startDate, period?.endDate),
        ),
      ],
    );
  }
}

class _ClosedPeriodWarning extends StatelessWidget {
  final String periodName;

  const _ClosedPeriodWarning({required this.periodName});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.orange.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Icon(Icons.lock_outline_rounded, color: Colors.orange),
          Expanded(
            child: Text(
              'Pay period "$periodName" is not open. Entries can only be added '
              'to or changed in an open pay period.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// Picks a date inside the pay period into a read-only text field.
Future<DateTime?> _pickEntryDate(
  BuildContext context, {
  required MessFoodingEntryContext entryContext,
  DateTime? current,
}) {
  final first = entryContext.payPeriod?.startDate ?? DateTime(2000);
  final last = entryContext.payPeriod?.endDate ?? DateTime(2100);
  return showAppDatePicker(
    context: context,
    initialDate: messFoodingClampDate(current ?? DateTime.now(), first, last),
    firstDate: first,
    lastDate: last,
  );
}

// ── Disbursement form ─────────────────────────────────────────────────────────

/// Create and edit form for a disbursement: a date inside the header's pay
/// period and an amount. It validates locally and pops the request payload; the
/// caller sends it (`MessFoodingDisbursementProvider.createItem` /
/// `updateItem`). A header has one disbursement per date.
class MessFoodingDisbursementFormModal extends StatefulWidget {
  final MessFoodingEntryContext entryContext;
  final MessFoodingDisbursementModel? initial;

  const MessFoodingDisbursementFormModal({
    super.key,
    required this.entryContext,
    this.initial,
  });

  @override
  State<MessFoodingDisbursementFormModal> createState() =>
      _MessFoodingDisbursementFormModalState();
}

class _MessFoodingDisbursementFormModalState
    extends State<MessFoodingDisbursementFormModal> {
  final _dateController = TextEditingController();
  final _amountController = TextEditingController();

  DateTime? _date;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.initial;
    if (entry != null) {
      _date = entry.date;
      _amountController.text = entry.amount.toStringAsFixed(2);
    } else {
      final period = widget.entryContext.payPeriod;
      _date = messFoodingClampDate(
        DateTime.now(),
        period?.startDate,
        period?.endDate,
      );
    }
    final date = _date;
    if (date != null) _dateController.text = messFoodingApiDate(date);
  }

  @override
  void dispose() {
    _dateController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await _pickEntryDate(
      context,
      entryContext: widget.entryContext,
      current: _date,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = messFoodingApiDate(picked);
    });
  }

  void _submit() {
    final amount = double.tryParse(_amountController.text.trim());
    String? problem;
    if (_date == null) {
      problem = 'Please select a date';
    } else if (amount == null || amount <= 0) {
      problem = 'Please enter an amount greater than 0';
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'mess_fooding_header': widget.entryContext.headerId,
      'date': messFoodingApiDate(_date!),
      'amount': amount!.toStringAsFixed(2),
    });
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.entryContext.periodIsOpen;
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
              icon: _isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit ? 'Edit Disbursement' : 'Add Disbursement',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _EntryContextCard(entryContext: widget.entryContext),
                  const SizedBox(height: 16),
                  if (!open) ...[
                    _ClosedPeriodWarning(
                      periodName:
                          widget.entryContext.payPeriod?.periodName ?? '',
                    ),
                    const SizedBox(height: 16),
                  ],

                  CustomTextFormField(
                    isRequired: true,
                    controller: _dateController,
                    label: 'Disbursement Date',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                    ),
                    onTap: _pickDate,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _amountController,
                    label: 'Amount (৳)',
                    hint: '0.00',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [InputFormatting.toDecimalPlaces()],
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: open ? _submit : null,
                    icon: Icon(
                      _isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      _isEdit ? 'Update Disbursement' : 'Save Disbursement',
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

// ── Collection form ───────────────────────────────────────────────────────────

/// Create and edit form for a collection record: an employee, a date inside the
/// header's pay period and the amount to withhold. It validates locally and
/// pops the request payload; the caller sends it
/// (`MessFoodingCollectionProvider.createItem` / `updateItem`).
///
/// The employee is picked from the company's paged, server-searched list, which
/// a provider owned by this form loads. Edit ([initial]) fixes the employee —
/// only the date and amount can change — and shows them as a card.
///
/// [remainingBudget] is what is left of the header's disbursements; the backend
/// refuses a collection that would exceed them, so the form shows the figure.
class MessFoodingCollectionFormModal extends StatelessWidget {
  final int companyId;
  final MessFoodingEntryContext entryContext;
  final MessFoodingCollectionModel? initial;
  final double? remainingBudget;

  const MessFoodingCollectionFormModal({
    super.key,
    required this.companyId,
    required this.entryContext,
    this.initial,
    this.remainingBudget,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MessFoodingCollectionFormProvider(
        repository: context.read<MessFoodingCollectionRepository>(),
        companyId: companyId,
        payPeriodId: entryContext.payPeriod?.id,
      ),
      child: _MessFoodingCollectionForm(
        entryContext: entryContext,
        initial: initial,
        remainingBudget: remainingBudget,
      ),
    );
  }
}

class _MessFoodingCollectionForm extends StatefulWidget {
  final MessFoodingEntryContext entryContext;
  final MessFoodingCollectionModel? initial;
  final double? remainingBudget;

  const _MessFoodingCollectionForm({
    required this.entryContext,
    required this.initial,
    required this.remainingBudget,
  });

  @override
  State<_MessFoodingCollectionForm> createState() =>
      _MessFoodingCollectionFormState();
}

class _MessFoodingCollectionFormState
    extends State<_MessFoodingCollectionForm> {
  final _dateController = TextEditingController();
  final _amountController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  Timer? _employeeDebounce;

  String? _employeeId;
  DateTime? _date;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controller.
    _employeeSearchController.addListener(() {
      _employeeDebounce?.cancel();
      _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        context.read<MessFoodingCollectionFormProvider>().searchEmployees(
          _employeeSearchController.text,
        );
      });
    });

    final entry = widget.initial;
    if (entry != null) {
      _employeeId = entry.employeeId;
      _date = entry.date;
      _amountController.text = entry.amount.toStringAsFixed(2);
    } else {
      final period = widget.entryContext.payPeriod;
      _date = messFoodingClampDate(
        DateTime.now(),
        period?.startDate,
        period?.endDate,
      );
    }
    final date = _date;
    if (date != null) _dateController.text = messFoodingApiDate(date);

    // Edit fixes the employee, so there is nothing to look up.
    if (!_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<MessFoodingCollectionFormProvider>().load();
      });
    }
  }

  @override
  void dispose() {
    _dateController.dispose();
    _amountController.dispose();
    _employeeSearchController.dispose();
    _employeeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await _pickEntryDate(
      context,
      entryContext: widget.entryContext,
      current: _date,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = messFoodingApiDate(picked);
    });
  }

  void _submit() {
    final amount = double.tryParse(_amountController.text.trim());
    String? problem;
    if (!_isEdit && _employeeId == null) {
      problem = 'Please select an employee';
    } else if (_date == null) {
      problem = 'Please select a date';
    } else if (amount == null || amount <= 0) {
      problem = 'Please enter an amount greater than 0';
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'mess_fooding_header': widget.entryContext.headerId,
      if (!_isEdit) 'employee': _employeeId,
      'date': messFoodingApiDate(_date!),
      'amount': amount!.toStringAsFixed(2),
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingCollectionFormProvider>();
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final open = widget.entryContext.periodIsOpen;
    final entry = widget.initial;
    final theme = Theme.of(context);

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
              icon: _isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit
                  ? 'Edit Collection Record'
                  : 'Add Collection Record',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _EntryContextCard(entryContext: widget.entryContext),
                  const SizedBox(height: 16),
                  if (!open) ...[
                    _ClosedPeriodWarning(
                      periodName:
                          widget.entryContext.payPeriod?.periodName ?? '',
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (entry != null)
                    InfoCardDetailed(
                      icon: Icons.person_outline_rounded,
                      color: AppTheme.primaryColor,
                      title: entry.employeeName,
                      rows: [
                        InfoRow(
                          icon: Icons.badge_outlined,
                          label: 'Employee ID',
                          value: entry.employeeId,
                        ),
                      ],
                    )
                  else
                    EntityFilterDropdown<MessFoodingEmployeeOption>(
                      isRequired: true,
                      label: 'Employee',
                      icon: Icons.person_outline_rounded,
                      defaultValue: 'Select Employee',
                      items: provider.employees,
                      displayText: (e) => e.label,
                      idOf: (e) => e.employeeId,
                      selectedId: _employeeId,
                      searchController: _employeeSearchController,
                      isLoading: loading,
                      hasMore: provider.employeesHasMore,
                      isLoadingMore: provider.employeesLoadingMore,
                      onLoadMore: provider.loadMoreEmployees,
                      onChanged: (id) {
                        setState(() => _employeeId = id as String?);
                        _employeeSearchController.clear();
                      },
                    ),
                  if (provider.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        provider.error!,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _dateController,
                    label: 'Date',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                    ),
                    onTap: _pickDate,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _amountController,
                    label: 'Amount (৳)',
                    hint: '0.00',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [InputFormatting.toDecimalPlaces()],
                  ),
                  if (widget.remainingBudget != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Remaining disbursement budget: '
                      '${formatMessFoodingAmount(widget.remainingBudget!)}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: open ? _submit : null,
                    icon: Icon(
                      _isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      _isEdit ? 'Update Record' : 'Save Collection Record',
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
