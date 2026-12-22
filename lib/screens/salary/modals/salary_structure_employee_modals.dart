import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import '../../../models/salary/salary_structure_models.dart';
import '../../../providers/salaryProviders/salary_structure_form_provider.dart';
import '../../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_structure_utils.dart';
import '../utils/salary_type_utils.dart';
import '../../../utils/date_formats.dart';

String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

// ── Assign ────────────────────────────────────────────────────────────────────

/// What the assign sheet asks for, ready for
/// `SalaryStructureDetailsProvider.assignEmployees`.
class SalaryStructureAssignDraft {
  final List<String> employeeCodes;

  /// `yyyy-MM-dd`.
  final String effectiveFrom;
  final String? effectiveTo;
  final String? customBaseSalary;
  final String? customHourlyRate;
  final String remarks;

  const SalaryStructureAssignDraft({
    required this.employeeCodes,
    required this.effectiveFrom,
    this.effectiveTo,
    this.customBaseSalary,
    this.customHourlyRate,
    required this.remarks,
  });
}

/// Assigns employees of the structure's company to it. Pops a
/// [SalaryStructureAssignDraft]; the caller sends it.
///
/// An employee holds a single assignment, so one who already has a structure is
/// moved onto this one (and a custom salary here replaces the old one) — the
/// sheet says so, because the list can't tell who they are. The employees are
/// the company's active ones, a paged list searched on the server.
class SalaryStructureAssignModal extends StatelessWidget {
  final int companyId;
  final String structureName;
  final bool isHourly;

  /// The structure's own pay, for the placeholder of the override field.
  final double? defaultAmount;

  const SalaryStructureAssignModal({
    super.key,
    required this.companyId,
    required this.structureName,
    required this.isHourly,
    this.defaultAmount,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructurePickerProvider(
        repository: context.read<SalaryStructureRepository>(),
        companyId: companyId,
        kind: SalaryStructurePickerKind.employees,
      ),
      child: _AssignSheet(
        structureName: structureName,
        isHourly: isHourly,
        defaultAmount: defaultAmount,
      ),
    );
  }
}

class _AssignSheet extends StatefulWidget {
  final String structureName;
  final bool isHourly;
  final double? defaultAmount;

  const _AssignSheet({
    required this.structureName,
    required this.isHourly,
    required this.defaultAmount,
  });

  @override
  State<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends State<_AssignSheet> {
  final _searchController = TextEditingController();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  final _amountController = TextEditingController();
  final _remarksController = TextEditingController();
  Timer? _debounce;

  List<BonusEmployeeOption> _selected = [];
  DateTime _effectiveFrom = DateTime.now();
  DateTime? _effectiveTo;

  @override
  void initState() {
    super.initState();
    _fromController.text = _dateParam(_effectiveFrom);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryStructurePickerProvider>().load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _amountController.dispose();
    _remarksController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryStructurePickerProvider>().search(query);
    });
  }

  Future<void> _pickFrom() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _effectiveFrom,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _effectiveFrom = picked;
      _fromController.text = _dateParam(picked);
    });
  }

  Future<void> _pickTo() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _effectiveTo ?? _effectiveFrom,
      firstDate: _effectiveFrom,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _effectiveTo = picked;
      _toController.text = _dateParam(picked);
    });
  }

  void _clearTo() => setState(() {
    _effectiveTo = null;
    _toController.clear();
  });

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final amountText = _amountController.text.trim();
    final amount = amountText.isEmpty ? null : double.tryParse(amountText);
    final to = _effectiveTo;

    String? problem;
    if (_selected.isEmpty) {
      problem = 'Please select at least one employee';
    } else if (to != null && to.isBefore(_effectiveFrom)) {
      problem = 'The end date cannot be before the start date';
    } else if (amountText.isNotEmpty && (amount == null || amount <= 0)) {
      problem = 'A custom salary must be greater than 0';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(
      context,
      SalaryStructureAssignDraft(
        employeeCodes: _selected.map((e) => e.employeeId).toList(),
        effectiveFrom: _dateParam(_effectiveFrom),
        effectiveTo: to == null ? null : _dateParam(to),
        customBaseSalary: !widget.isHourly && amount != null
            ? salaryTypeAmountText(amount)
            : null,
        customHourlyRate: widget.isHourly && amount != null
            ? salaryTypeAmountText(amount)
            : null,
        remarks: _remarksController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructurePickerProvider>();
    final theme = Theme.of(context);
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final defaultAmount = widget.defaultAmount;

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
              icon: Icons.person_add_alt_1_rounded,
              title: 'Assign Employees',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Assign employees to ${widget.structureName}. An employee '
                    'who already has a salary structure is moved onto this '
                    'one.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),

                  MultiSelectSearchableDropdown<BonusEmployeeOption>(
                    label: 'Employees',
                    isRequired: true,
                    icon: Icons.people_outline_rounded,
                    hint: 'Search by name or ID…',
                    searchHint: 'Search by name or ID…',
                    options: provider.employees,
                    selectedItems: _selected,
                    idOf: (e) => e.employeeId,
                    chipLabel: (e) =>
                        e.fullName.isEmpty ? e.employeeId : e.fullName,
                    isLoading: loading,
                    hasMore: provider.hasMore,
                    isLoadingMore: provider.isLoadingMore,
                    onLoadMore: provider.loadMore,
                    searchController: _searchController,
                    onSearchChanged: _onSearch,
                    onChanged: (next) => setState(() => _selected = next),
                    optionBuilder: (context, employee, isSelected) =>
                        _EmployeeOptionRow(employee: employee),
                  ),
                  if (provider.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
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
                    controller: _fromController,
                    label: 'Effective From',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                    ),
                    onTap: _pickFrom,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _toController,
                    label: 'Effective To (optional)',
                    hint: 'Open-ended',
                    isReadOnly: true,
                    suffixIcon: _effectiveTo == null
                        ? const Icon(Icons.calendar_today_outlined, size: 18)
                        : IconButton(
                            tooltip: 'Clear end date',
                            onPressed: _clearTo,
                            icon: const Icon(Icons.close_rounded),
                          ),
                    onTap: _pickTo,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _amountController,
                    label: widget.isHourly
                        ? 'Custom Hourly Rate (৳ / hour, optional)'
                        : 'Custom Base Salary (৳ / month, optional)',
                    hint: defaultAmount == null
                        ? 'Leave blank to use the structure\'s pay'
                        : 'Leave blank for '
                              '${formatSalaryStructureAmount(defaultAmount, hourly: widget.isHourly)}',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [InputFormatting.toDecimalPlaces()],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'If set, it replaces the structure\'s pay for every '
                    'selected employee.',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _remarksController,
                    label: 'Remarks (optional)',
                    hint: 'Notes about this assignment',
                    minLines: 2,
                    maxLines: 4,
                    inputFormatters: [LengthLimitingTextInputFormatter(300)],
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: Text(
                      _selected.isEmpty
                          ? 'Assign Employees'
                          : 'Assign ${_selected.length} '
                                'Employee${_selected.length == 1 ? '' : 's'}',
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

class _EmployeeOptionRow extends StatelessWidget {
  final BonusEmployeeOption employee;

  const _EmployeeOptionRow({required this.employee});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = [
      employee.designationName,
      employee.departmentName,
    ].where((e) => e != null && e.isNotEmpty).join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              employee.fullName.isEmpty
                  ? employee.employeeId
                  : employee.fullName,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            GenericChip(
              label: employee.employeeId,
              color: Colors.grey,
              fontSize: theme.textTheme.labelMedium?.fontSize,
            ),
          ],
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            style: theme.textTheme.labelLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }
}

// ── Remove ────────────────────────────────────────────────────────────────────

/// What the remove sheet asks for, ready for
/// `SalaryStructureDetailsProvider.removeEmployees`.
class SalaryStructureRemoveDraft {
  final List<String> employeeCodes;

  /// `yyyy-MM-dd`; `null` deletes the assignments.
  final String? effectiveTo;

  const SalaryStructureRemoveDraft({
    required this.employeeCodes,
    this.effectiveTo,
  });
}

/// Confirms removing [employees] from a structure and pops a
/// [SalaryStructureRemoveDraft]; the caller sends it.
///
/// The employees are shown as chips that can be taken off the list. The only
/// choice the backend offers is what happens to an assignment: with an end date
/// it ends that day and stays as inactive history, without one it is deleted.
class SalaryStructureRemoveModal extends StatefulWidget {
  final String structureName;
  final List<SalaryStructureEmployeeModel> employees;

  /// Whether the list is every employee of the structure ("Remove All"), which
  /// the sheet says outright.
  final bool isAll;

  const SalaryStructureRemoveModal({
    super.key,
    required this.structureName,
    required this.employees,
    this.isAll = false,
  });

  @override
  State<SalaryStructureRemoveModal> createState() =>
      _SalaryStructureRemoveModalState();
}

class _SalaryStructureRemoveModalState
    extends State<SalaryStructureRemoveModal> {
  final _toController = TextEditingController();
  final _employeesScrollController = ScrollController();
  late List<SalaryStructureEmployeeModel> _targets;
  DateTime? _effectiveTo;

  @override
  void initState() {
    super.initState();
    _targets = List.of(widget.employees);
  }

  @override
  void dispose() {
    _toController.dispose();
    _employeesScrollController.dispose();
    super.dispose();
  }

  Future<void> _pickTo() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _effectiveTo ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _effectiveTo = picked;
      _toController.text = _dateParam(picked);
    });
  }

  void _clearTo() => setState(() {
    _effectiveTo = null;
    _toController.clear();
  });

  void _submit() {
    final to = _effectiveTo;
    // The backend refuses an end date before an assignment began, for the whole
    // batch; say which employee so it can be taken off the list.
    if (to != null) {
      for (final employee in _targets) {
        final from = employee.effectiveFrom;
        if (from != null && to.isBefore(from)) {
          CustomToast.showToast(
            'The end date is before ${employee.displayName}\'s assignment '
            'started (${formatSalaryStructureDate(from)})',
            type: ToastType.warning,
          );
          return;
        }
      }
    }
    Navigator.pop(
      context,
      SalaryStructureRemoveDraft(
        employeeCodes: _targets.map((e) => e.employeeCode).toList(),
        effectiveTo: to == null ? null : _dateParam(to),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = _targets.length;
    final to = _effectiveTo;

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
              icon: Icons.person_remove_alt_1_rounded,
              title: widget.isAll ? 'Remove All Employees' : 'Remove Employees',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: ShapeDecoration(
                      color: AppTheme.dangerColor.withAlpha(24),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.dangerColor,
                        ),
                        Expanded(
                          child: Text(
                            widget.isAll
                                ? 'This unassigns every employee from '
                                      '${widget.structureName}. Their previous assignment records will be deleted or ended.'
                                : 'This unassigns the employees below from '
                                      '${widget.structureName}. Their previous assignment records will be deleted or ended.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Employees ($count)',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_targets.isEmpty)...[
                    Text(
                      'No employees selected for removal.',
                      style: theme.textTheme.bodySmall,
                    )
                  ]
                  else...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.blueGrey.withAlpha(30)
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: 300
                        ),
                        child: Scrollbar(
                          controller: _employeesScrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _employeesScrollController,
                            child: Wrap(
                              spacing: 6,
                              // runSpacing: 6,
                              children: [
                                for (final employee in _targets)
                                  InputChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: employee.employeeCode,
                                            style: theme.textTheme.labelLarge?.copyWith(
                                              color: AppTheme.secondaryColor
                                            ),
                                          ),
                                          TextSpan(
                                            text: " · ${employee.displayName}",
                                            style: theme.textTheme.labelLarge,
                                          )
                                        ]
                                      ),
                                    ),
                                    onDeleted: _targets.length > 1
                                        ? () => setState(
                                          () => _targets.remove(employee),
                                    )
                                        : null,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                    
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _toController,
                    label: 'End assignments on (optional)',
                    hint: 'Leave blank to delete them',
                    isReadOnly: true,
                    suffixIcon: to == null
                        ? const Icon(Icons.calendar_today_outlined, size: 18)
                        : IconButton(
                            tooltip: 'Clear end date',
                            onPressed: _clearTo,
                            icon: const Icon(Icons.close_rounded),
                          ),
                    onTap: _pickTo,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    to == null
                        ? 'Without an end date the assignments are deleted.'
                        : 'Each assignment ends on that day and stays as '
                              'inactive history.',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.dangerColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _targets.isEmpty ? null : _submit,
                    icon: const Icon(Icons.person_remove_alt_1_rounded),
                    label: Text(
                      'Remove $count Employee${count == 1 ? '' : 's'}',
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
