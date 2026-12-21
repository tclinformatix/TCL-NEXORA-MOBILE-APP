import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_pay_item_models.dart';
import '../../../providers/employeeProviders/employee_pay_item_form_provider.dart';
import '../../../repositories/employeeRepositories/employee_pay_item_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salary/utils/salary_type_utils.dart';
import '../utils/employee_pay_item_utils.dart';

/// Create / edit form of an employee benefit or deduction. It validates locally
/// and pops the request payload; the caller sends it
/// (`EmployeePayItemsProvider.createItem` /
/// `EmployeePayItemDetailsProvider.updateItem`).
///
/// Creating picks the employee and the type from the company's paged,
/// server-searched lists, which live in a provider owned by this form
/// ([EmployeePayItemFormProvider]). The company is the one the list is open on,
/// shown read-only: a record belongs to the employee's company.
///
/// Editing ([initial]) fixes the employee and the type — the backend ignores a
/// change to either, since a different one is a new record — and shows both as
/// read-only cards, so the payload carries only the amount, the dates, the
/// status and the remarks.
class EmployeePayItemFormModal extends StatelessWidget {
  final EmployeePayItemConfig config;
  final EmployeePayItemRepository repository;
  final int companyId;

  /// The companies the user may use; only read to show the company's name.
  final List<EmployeeCompanyOption> companies;
  final EmployeePayItemDetail? initial;

  const EmployeePayItemFormModal({
    super.key,
    required this.config,
    required this.repository,
    required this.companyId,
    this.companies = const [],
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmployeePayItemFormProvider(
        repository: repository,
        companyId: companyId,
      ),
      child: _EmployeePayItemForm(
        config: config,
        companies: companies,
        initial: initial,
      ),
    );
  }
}

class _EmployeePayItemForm extends StatefulWidget {
  final EmployeePayItemConfig config;
  final List<EmployeeCompanyOption> companies;
  final EmployeePayItemDetail? initial;

  const _EmployeePayItemForm({
    required this.config,
    required this.companies,
    required this.initial,
  });

  @override
  State<_EmployeePayItemForm> createState() => _EmployeePayItemFormState();
}

class _EmployeePayItemFormState extends State<_EmployeePayItemForm> {
  final _amountController = TextEditingController();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _typeSearchController = TextEditingController();

  Timer? _employeeDebounce;
  Timer? _typeDebounce;

  String? _employeeId;
  int? _typeId;
  DateTime? _effectiveFrom;
  DateTime? _effectiveTo;
  bool _isActive = true;

  bool get _isEdit => widget.initial != null;
  EmployeePayItemConfig get _config => widget.config;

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
    _typeSearchController.addListener(
      () => _debounced(
        _typeSearchController,
        (t) => _typeDebounce = t,
        _typeDebounce,
        (p, q) => p.searchTypes(q),
      ),
    );

    final record = widget.initial;
    if (record != null) {
      _employeeId = record.employeeId;
      _typeId = record.typeId;
      _effectiveFrom = record.effectiveFrom;
      _effectiveTo = record.effectiveTo;
      _isActive = record.isActive;
      // The amount to edit is the record's own, not the type's default it
      // falls back on: blank means "use the type's".
      final own = record.overrideAmount;
      if (own != null && own > 0) {
        _amountController.text = salaryTypeAmountText(own);
      } else if (record.amount != null) {
        _amountController.text = salaryTypeAmountText(record.amount!);
      }
      _remarksController.text = record.remarks;
    } else {
      _effectiveFrom = employeeToday();
    }
    _showDate(_fromController, _effectiveFrom);
    _showDate(_toController, _effectiveTo);

    // Editing needs no option lists: the employee and the type are fixed.
    if (!_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<EmployeePayItemFormProvider>().load();
      });
    }
  }

  static void _showDate(TextEditingController controller, DateTime? date) {
    controller.text = date == null ? '' : employeeApiDate(date);
  }

  void _debounced(
    TextEditingController controller,
    void Function(Timer) store,
    Timer? previous,
    Future<void> Function(EmployeePayItemFormProvider, String) search,
  ) {
    previous?.cancel();
    store(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<EmployeePayItemFormProvider>(), controller.text);
      }),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _typeSearchController.dispose();
    _employeeDebounce?.cancel();
    _typeDebounce?.cancel();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? current, {DateTime? first}) {
    return showAppDatePicker(
      context: context,
      initialDate: current ?? first ?? DateTime.now(),
      firstDate: first ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> _pickFrom() async {
    final picked = await _pick(_effectiveFrom);
    if (picked == null) return;
    setState(() {
      _effectiveFrom = picked;
      _showDate(_fromController, picked);
    });
  }

  Future<void> _pickTo() async {
    final picked = await _pick(_effectiveTo, first: _effectiveFrom);
    if (picked == null) return;
    setState(() {
      _effectiveTo = picked;
      _showDate(_toController, picked);
    });
  }

  void _clearTo() => setState(() {
    _effectiveTo = null;
    _toController.clear();
  });

  // ── Submit ────────────────────────────────────────────────────────────────

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final amount = employeePayItemAmountOf(_amountController.text);
    final from = _effectiveFrom;
    final to = _effectiveTo;
    final cap = widget.initial?.maxAmount;

    String? problem;
    if (!_isEdit && _employeeId == null) {
      problem = 'Please select an employee';
    } else if (!_isEdit && _typeId == null) {
      problem = 'Please select a ${_config.typeLabel.toLowerCase()}';
    } else if (amount == null || amount.isNaN || amount <= 0) {
      problem = 'Please enter a valid positive amount';
    } else if (from == null) {
      problem = 'Please select an effective from date';
    } else if (to != null && to.isBefore(from)) {
      problem = 'Effective to date must be on or after the effective from date';
    } else if (_config.isDeduction && cap != null && cap > 0 && amount > cap) {
      // The backend refuses it, so the form does before the round trip.
      problem =
          'The deduction amount cannot exceed the maximum of '
          '${formatSalaryTypeAmount(cap)}';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'employee': _employeeId,
      if (!_isEdit) _config.kind.typeKey: _typeId,
      'amount': salaryTypeAmountText(amount!),
      'effective_from': employeeApiDate(from!),
      'effective_to': to == null ? null : employeeApiDate(to),
      'is_active': _isActive,
      'remarks': _remarksController.text.trim(),
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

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
              title: _isEdit
                  ? 'Edit ${_config.modelName}'
                  : 'Create ${_config.modelName}',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<EmployeePayItemFormProvider>();
    final textTheme = Theme.of(context).textTheme;
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final initial = widget.initial;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (_isEdit) ...[
            InfoCardDetailed(
              icon: Icons.person_outline_rounded,
              color: AppTheme.primaryColor,
              title: initial!.employeeName,
              subtitle: initial.employeeId,
              rows: [
                InfoRow(
                  icon: Icons.account_tree_outlined,
                  label: 'Department',
                  value: initial.employee?.department ?? '—',
                ),
                InfoRow(
                  icon: Icons.badge_outlined,
                  label: 'Designation',
                  value: initial.employee?.designation ?? '—',
                ),
                InfoRow(
                  icon: _config.typeIcon,
                  label: _config.typeLabel,
                  value: initial.type == null
                      ? '—'
                      : '${initial.type!.name} (${initial.type!.code})',
                ),
              ],
            ),
          ] else ...[
            // The company is the list's: shown, not changeable.
            CompanyFilterDropdown<EmployeeCompanyOption>(
              items: widget.companies,
              displayText: (c) => c.name,
              idOf: (c) => c.id,
              selectedId: provider.companyId,
              searchController: _companySearchController,
              filterLocally: true,
              enabled: false,
              onChanged: (_) {},
            ),
            const SizedBox(height: 16),

            EntityFilterDropdown<EmployeePayItemEmployeeOption>(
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
            const SizedBox(height: 16),

            EntityFilterDropdown<EmployeePayItemTypeOption>(
              isRequired: true,
              label: _config.typeLabel,
              icon: _config.typeIcon,
              defaultValue: 'Select ${_config.typeLabel}',
              items: provider.types,
              displayText: (t) => t.label,
              idOf: (t) => t.id,
              selectedId: _typeId,
              searchController: _typeSearchController,
              isLoading: loading,
              hasMore: provider.typesHasMore,
              isLoadingMore: provider.typesLoadingMore,
              onLoadMore: provider.loadMoreTypes,
              onChanged: (id) {
                setState(() => _typeId = id as int?);
                _typeSearchController.clear();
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
          ],
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _amountController,
            label: 'Amount (৳)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _fromController,
            label: 'Effective From',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickFrom,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _toController,
            label: 'Effective To',
            hint: 'Open ended',
            isReadOnly: true,
            suffixIcon: _effectiveTo == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    tooltip: 'Clear effective to',
                    onPressed: _clearTo,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
            onTap: _pickTo,
          ),
          const SizedBox(height: 8),

          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
            title: Text(salaryTypeStatusLabel(_isActive)),
            subtitle: Text(
              'Only an active ${_config.lowerSingular} counts in payroll.',
            ),
          ),
          const SizedBox(height: 8),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Optional notes',
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              _isEdit ? Icons.check_circle_outline_rounded : Icons.save_rounded,
            ),
            label: Text(
              _isEdit
                  ? 'Update ${_config.singular}'
                  : 'Create ${_config.singular}',
            ),
          ),
        ],
      ),
    );
  }
}
