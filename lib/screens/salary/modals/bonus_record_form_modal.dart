import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/salary/bonus_record_models.dart';
import '../../../providers/salaryProviders/bonus_record_form_provider.dart';
import '../../../repositories/salaryRepositories/bonus_record_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/bonus_utils.dart';
import '../utils/salary_type_utils.dart';
import '../../../utils/date_formats.dart';

/// Create and edit form for a bonus record. It validates locally and pops the
/// request payload; the caller sends it (`BonusRecordProvider.createBonusRecord`
/// / `BonusRecordDetailsProvider.updateBonusRecord`).
///
/// The employee, bonus type and pay period are picked from the company's
/// paged, server-searched lists, which live in a provider owned by this form
/// ([BonusRecordFormProvider]) so it works the same from the list and from the
/// details page. When both an employee and a bonus type are chosen the form asks
/// what the type works out to for that employee and shows the salary and rule
/// behind it; on create the calculated figure also fills the amount (the user can
/// change it — the amount typed is what gets paid).
///
/// Edit ([initial]) fixes the employee and shows them as a card; the backend only
/// edits a pending record, and the detail response carries no company, so the
/// caller passes [companyId] (the company the list was open on).
class BonusRecordFormModal extends StatelessWidget {
  final int companyId;
  final BonusRecordDetailModel? initial;

  const BonusRecordFormModal({
    super.key,
    required this.companyId,
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => BonusRecordFormProvider(
        repository: context.read<BonusRecordRepository>(),
        companyId: companyId,
        fixedEmployeeId: initial?.employee?.employeeId,
      ),
      child: _BonusRecordForm(initial: initial),
    );
  }
}

class _BonusRecordForm extends StatefulWidget {
  final BonusRecordDetailModel? initial;

  const _BonusRecordForm({required this.initial});

  @override
  State<_BonusRecordForm> createState() => _BonusRecordFormState();
}

class _BonusRecordFormState extends State<_BonusRecordForm> {
  final _amountController = TextEditingController();
  final _dateController = TextEditingController();
  final _remarksController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _bonusTypeSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _employeeDebounce;
  Timer? _bonusTypeDebounce;
  Timer? _payPeriodDebounce;

  String? _employeeId;
  int? _bonusTypeId;
  int? _payPeriodId;
  DateTime? _bonusDate;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controllers.
    _employeeSearchController.addListener(
      () => _debounced(
        _employeeSearchController,
        (t) => _employeeDebounce = t,
        _employeeDebounce,
        (p, q) => p.searchEmployees(q),
      ),
    );
    _bonusTypeSearchController.addListener(
      () => _debounced(
        _bonusTypeSearchController,
        (t) => _bonusTypeDebounce = t,
        _bonusTypeDebounce,
        (p, q) => p.searchBonusTypes(q),
      ),
    );
    _payPeriodSearchController.addListener(
      () => _debounced(
        _payPeriodSearchController,
        (t) => _payPeriodDebounce = t,
        _payPeriodDebounce,
        (p, q) => p.searchPayPeriods(q),
      ),
    );
    _amountController.addListener(_rebuild);

    final record = widget.initial;
    if (record != null) {
      _employeeId = record.employee?.employeeId;
      _bonusTypeId = record.bonusType?.id;
      _payPeriodId = record.payPeriod?.id;
      _bonusDate = record.bonusDate;
      if (record.bonusDate != null) {
        _dateController.text = _dateParam(record.bonusDate!);
      }
      final amount = record.bonusAmount;
      if (amount != null) _amountController.text = salaryTypeAmountText(amount);
      _remarksController.text = record.remarks;
    } else {
      _bonusDate = DateTime.now();
      _dateController.text = _dateParam(_bonusDate!);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<BonusRecordFormProvider>().load();
      // Editing: show how the record's own type works out for its employee.
      if (mounted && _isEdit) unawaited(_refreshPreview(autofill: false));
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

  void _debounced(
    TextEditingController controller,
    void Function(Timer) store,
    Timer? previous,
    Future<void> Function(BonusRecordFormProvider, String) search,
  ) {
    previous?.cancel();
    store(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<BonusRecordFormProvider>(), controller.text);
      }),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _dateController.dispose();
    _remarksController.dispose();
    _employeeSearchController.dispose();
    _bonusTypeSearchController.dispose();
    _payPeriodSearchController.dispose();
    _employeeDebounce?.cancel();
    _bonusTypeDebounce?.cancel();
    _payPeriodDebounce?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _bonusDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _bonusDate = picked;
      _dateController.text = _dateParam(picked);
    });
  }

  // ── Option lists (with the current pick kept resolvable) ──────────────────

  /// The bonus type options plus the record's own type when the loaded page
  /// doesn't hold it (it may be inactive now, and the list only has active ones).
  List<BonusTypeOption> _bonusTypeItems(List<BonusTypeOption> loaded) {
    final own = widget.initial?.bonusType;
    if (own == null || loaded.any((t) => t.id == own.id)) return loaded;
    return [
      BonusTypeOption(
        id: own.id,
        bonusName: own.bonusName,
        bonusCode: own.bonusCode,
        calculationType: own.calculationType,
        defaultAmount: own.defaultAmount,
        percentage: own.percentage,
      ),
      ...loaded,
    ];
  }

  List<BonusPayPeriodOption> _payPeriodItems(
    List<BonusPayPeriodOption> loaded,
  ) {
    final own = widget.initial?.payPeriod;
    if (own == null || loaded.any((p) => p.id == own.id)) return loaded;
    return [
      BonusPayPeriodOption(
        id: own.id,
        periodName: own.periodName,
        startDate: own.startDate,
        endDate: own.endDate,
      ),
      ...loaded,
    ];
  }

  BonusTypeOption? _selectedBonusType(List<BonusTypeOption> options) {
    final id = _bonusTypeId;
    if (id == null) return null;
    for (final t in options) {
      if (t.id == id) return t;
    }
    return null;
  }

  // ── Picks ─────────────────────────────────────────────────────────────────

  void _onEmployeeChanged(String? id) {
    setState(() => _employeeId = id);
    _employeeSearchController.clear();
    _refreshPreview(autofill: true);
  }

  void _onBonusTypeChanged(int? id) {
    setState(() => _bonusTypeId = id);
    _bonusTypeSearchController.clear();
    _refreshPreview(autofill: true);
  }

  Future<void> _refreshPreview({required bool autofill}) async {
    final provider = context.read<BonusRecordFormProvider>();
    final employeeId = _employeeId;
    final typeId = _bonusTypeId;
    if (employeeId == null || typeId == null) {
      provider.clearPreview();
      return;
    }
    await provider.loadPreview(employeeId: employeeId, bonusTypeId: typeId);
    // Only a create fills the amount, and only for the pair still picked.
    if (!mounted ||
        !autofill ||
        _isEdit ||
        employeeId != _employeeId ||
        typeId != _bonusTypeId) {
      return;
    }
    final calculated = provider.preview?.calculatedAmount;
    final fallback = _selectedBonusType(provider.bonusTypes)?.defaultAmount;
    final amount = calculated ?? fallback;
    if (amount != null && amount > 0) {
      setState(() => _amountController.text = salaryTypeAmountText(amount));
    }
  }

  double? get _amount => double.tryParse(_amountController.text.trim());

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final amount = _amount;
    String? problem;
    if (!_isEdit && _employeeId == null) {
      problem = 'Please select an employee';
    } else if (_bonusTypeId == null) {
      problem = 'Please select a bonus type';
    } else if (_payPeriodId == null) {
      problem = 'Please select a pay period';
    } else if (amount == null || amount <= 0) {
      problem = 'Please enter a bonus amount greater than 0';
    } else if (_bonusDate == null) {
      problem = 'Please select a bonus date';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'employee': _employeeId,
      'bonus_type': _bonusTypeId,
      'pay_period': _payPeriodId,
      'bonus_amount': salaryTypeAmountText(amount!),
      'bonus_date': _dateParam(_bonusDate!),
      'remarks': _remarksController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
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
              title: _isEdit ? 'Edit Bonus Record' : 'Create Bonus Record',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<BonusRecordFormProvider>();
    final textTheme = Theme.of(context).textTheme;
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final bonusTypes = _bonusTypeItems(provider.bonusTypes);
    final payPeriods = _payPeriodItems(provider.payPeriods);
    final employee = widget.initial?.employee;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (employee != null)
            InfoCardDetailed(
              icon: Icons.person_outline_rounded,
              color: AppTheme.primaryColor,
              title: employee.fullName,
              subtitle: employee.employeeId,
              rows: [
                InfoRow(
                  icon: Icons.account_tree_outlined,
                  label: 'Department',
                  value: employee.department ?? '—',
                ),
                InfoRow(
                  icon: Icons.badge_outlined,
                  label: 'Designation',
                  value: employee.designation ?? '—',
                ),
              ],
            )
          else
            EntityFilterDropdown<BonusEmployeeOption>(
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
              onChanged: (id) => _onEmployeeChanged(id as String?),
            ),
          const SizedBox(height: 16),

          EntityFilterDropdown<BonusTypeOption>(
            isRequired: true,
            label: 'Bonus Type',
            icon: Icons.card_giftcard_rounded,
            defaultValue: 'Select Bonus Type',
            items: bonusTypes,
            displayText: (t) => t.label,
            idOf: (t) => t.id,
            selectedId: _bonusTypeId,
            searchController: _bonusTypeSearchController,
            isLoading: loading,
            hasMore: provider.bonusTypesHasMore,
            isLoadingMore: provider.bonusTypesLoadingMore,
            onLoadMore: provider.loadMoreBonusTypes,
            onChanged: (id) => _onBonusTypeChanged(id as int?),
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<BonusPayPeriodOption>(
            isRequired: true,
            label: 'Pay Period',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Pay Period',
            items: payPeriods,
            displayText: (p) => p.periodName,
            idOf: (p) => p.id,
            selectedId: _payPeriodId,
            searchController: _payPeriodSearchController,
            isLoading: loading,
            hasMore: provider.payPeriodsHasMore,
            isLoadingMore: provider.payPeriodsLoadingMore,
            onLoadMore: provider.loadMorePayPeriods,
            onChanged: (id) {
              setState(() => _payPeriodId = id as int?);
              _payPeriodSearchController.clear();
            },
          ),
          if (provider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                provider.error!,
                style: textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _amountController,
            label: 'Bonus Amount (৳)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _dateController,
            label: 'Bonus Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickDate,
          ),
          const SizedBox(height: 16),

          if (provider.previewStatus != DataUiStatus.initial) ...[
            BonusBreakdownCard(
              status: provider.previewStatus,
              error: provider.previewError,
              preview: provider.preview,
              enteredAmount: _amount,
              onUseAmount: (amount) => setState(
                () => _amountController.text = salaryTypeAmountText(amount),
              ),
            ),
            const SizedBox(height: 16),
          ],

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Optional notes or justification',
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              _isEdit ? Icons.check_circle_outline_rounded : Icons.save_rounded,
            ),
            label: Text(_isEdit ? 'Save Changes' : 'Create Bonus Record'),
          ),
        ],
      ),
    );
  }
}
