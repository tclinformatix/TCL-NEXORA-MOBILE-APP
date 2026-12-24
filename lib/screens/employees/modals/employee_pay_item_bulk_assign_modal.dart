import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_pay_item_models.dart';
import '../../../providers/employeeProviders/employee_pay_item_form_provider.dart';
import '../../../providers/leaveManagementProviders/paged_option_list.dart';
import '../../../repositories/employeeRepositories/employee_pay_item_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salary/utils/salary_type_utils.dart';
import '../utils/employee_pay_item_utils.dart';

/// Bulk Assign: gives one type to many employees, or a different type, date and
/// amount to each of several. It validates locally and pops the list of create
/// bodies; the caller sends them in one all-or-nothing `bulk-create/` call
/// (`EmployeePayItemsProvider.bulkCreate`).
///
/// Two ways in, as on the web: **Batch** — one type, date and amount for every
/// employee ticked in a searchable multi-select — and **Line items** — a card
/// per row, each with its own employee, type, date and amount. The option lists
/// are the company's, paged and server-searched, in a provider owned by this
/// sheet ([EmployeePayItemFormProvider]).
class EmployeePayItemBulkAssignModal extends StatelessWidget {
  final EmployeePayItemConfig config;
  final EmployeePayItemRepository repository;
  final int companyId;
  final List<EmployeeCompanyOption> companies;

  const EmployeePayItemBulkAssignModal({
    super.key,
    required this.config,
    required this.repository,
    required this.companyId,
    this.companies = const [],
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmployeePayItemFormProvider(
        repository: repository,
        companyId: companyId,
      )..load(),
      child: _BulkAssignForm(config: config, companies: companies),
    );
  }
}

enum _Mode { batch, lines }

/// One card of the line-items mode. Owns its text controllers.
class _Line {
  final amount = TextEditingController();
  final from = TextEditingController();
  final employeeSearch = TextEditingController();
  final typeSearch = TextEditingController();
  String? employeeId;
  int? typeId;
  DateTime? effectiveFrom;

  _Line({this.typeId, this.effectiveFrom, String amountText = ''}) {
    amount.text = amountText;
    final date = effectiveFrom;
    from.text = date == null ? '' : employeeApiDate(date);
  }

  bool get isBlank =>
      employeeId == null && typeId == null && amount.text.trim().isEmpty;

  void dispose() {
    amount.dispose();
    from.dispose();
    employeeSearch.dispose();
    typeSearch.dispose();
  }
}

class _BulkAssignForm extends StatefulWidget {
  final EmployeePayItemConfig config;
  final List<EmployeeCompanyOption> companies;

  const _BulkAssignForm({required this.config, required this.companies});

  @override
  State<_BulkAssignForm> createState() => _BulkAssignFormState();
}

class _BulkAssignFormState extends State<_BulkAssignForm> {
  _Mode _mode = _Mode.batch;

  // Batch
  final _batchAmount = TextEditingController();
  final _batchFrom = TextEditingController();
  final _companySearchController = TextEditingController();
  final _batchTypeSearch = TextEditingController();
  final _batchEmployeeSearch = TextEditingController();
  Timer? _typeDebounce;
  Timer? _employeeDebounce;
  int? _batchTypeId;
  DateTime? _batchEffectiveFrom;
  final List<EmployeePayItemEmployeeOption> _selectedEmployees = [];

  // Lines
  final List<_Line> _lines = [];

  EmployeePayItemConfig get _config => widget.config;

  @override
  void initState() {
    super.initState();
    _batchEffectiveFrom = employeeToday();
    _batchFrom.text = employeeApiDate(_batchEffectiveFrom!);
    _lines.add(_Line(effectiveFrom: _batchEffectiveFrom));

    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controllers.
    _batchTypeSearch.addListener(
      () => _debounced(
        _batchTypeSearch,
        (t) => _typeDebounce = t,
        _typeDebounce,
        (p, q) => p.searchTypes(q),
      ),
    );
    _batchEmployeeSearch.addListener(
      () => _debounced(
        _batchEmployeeSearch,
        (t) => _employeeDebounce = t,
        _employeeDebounce,
        (p, q) => p.searchEmployees(q),
      ),
    );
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
    _batchAmount.dispose();
    _batchFrom.dispose();
    _companySearchController.dispose();
    _batchTypeSearch.dispose();
    _batchEmployeeSearch.dispose();
    _typeDebounce?.cancel();
    _employeeDebounce?.cancel();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime? current) {
    return showAppDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> _pickBatchFrom() async {
    final picked = await _pickDate(_batchEffectiveFrom);
    if (picked == null) return;
    setState(() {
      _batchEffectiveFrom = picked;
      _batchFrom.text = employeeApiDate(picked);
    });
  }

  Future<void> _pickLineFrom(_Line line) async {
    final picked = await _pickDate(line.effectiveFrom);
    if (picked == null) return;
    setState(() {
      line.effectiveFrom = picked;
      line.from.text = employeeApiDate(picked);
    });
  }

  void _addLine() => setState(() {
    final last = _lines.isEmpty ? null : _lines.last;
    // A new row starts from the previous one's type, date and amount, which is
    // usually what the next employee gets.
    _lines.add(
      _Line(
        typeId: last?.typeId ?? _batchTypeId,
        effectiveFrom: last?.effectiveFrom ?? _batchEffectiveFrom,
        amountText: last?.amount.text ?? _batchAmount.text,
      ),
    );
  });

  void _removeLine(_Line line) {
    if (_lines.length <= 1) return;
    setState(() => _lines.remove(line));
    // The card's boxes are gone from the tree after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => line.dispose());
  }

  // ── Payload ───────────────────────────────────────────────────────────────

  Map<String, dynamic> _body({
    required String employeeId,
    required int typeId,
    required DateTime from,
    required double amount,
  }) => {
    'employee': employeeId,
    _config.kind.typeKey: typeId,
    'effective_from': employeeApiDate(from),
    'amount': salaryTypeAmountText(amount),
  };

  /// The create bodies of the current mode, or null (after warning) when
  /// something is missing.
  List<Map<String, dynamic>>? _payload() {
    if (_mode == _Mode.batch) {
      final amount = employeePayItemAmountOf(_batchAmount.text);
      String? problem;
      if (_batchTypeId == null) {
        problem = '${_config.typeLabel} is required';
      } else if (_batchEffectiveFrom == null) {
        problem = 'Please select an effective from date';
      } else if (amount == null || amount.isNaN || amount <= 0) {
        problem = 'Please enter a valid positive amount';
      } else if (_selectedEmployees.isEmpty) {
        problem = 'Please select at least one employee';
      }
      if (problem != null) {
        _warn(problem);
        return null;
      }
      return [
        for (final employee in _selectedEmployees)
          _body(
            employeeId: employee.employeeId,
            typeId: _batchTypeId!,
            from: _batchEffectiveFrom!,
            amount: amount!,
          ),
      ];
    }

    final bodies = <Map<String, dynamic>>[];
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      if (line.isBlank) continue;
      final amount = employeePayItemAmountOf(line.amount.text);
      final complete =
          line.employeeId != null &&
          line.typeId != null &&
          line.effectiveFrom != null &&
          amount != null &&
          !amount.isNaN &&
          amount > 0;
      if (!complete) {
        _warn(
          'Row ${i + 1} is incomplete: it needs an employee, a '
          '${_config.typeLabel.toLowerCase()}, a date and a positive amount',
        );
        return null;
      }
      bodies.add(
        _body(
          employeeId: line.employeeId!,
          typeId: line.typeId!,
          from: line.effectiveFrom!,
          amount: amount,
        ),
      );
    }
    if (bodies.isEmpty) {
      _warn('Please fill in at least one row');
      return null;
    }
    return bodies;
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final payload = _payload();
    if (payload == null) return;
    Navigator.pop(context, payload);
  }

  /// How many records the sheet would create and what they come to, for the
  /// banner and the button. Rows that are not complete yet do not count.
  ({int count, double total}) _summary() {
    if (_mode == _Mode.batch) {
      final amount = employeePayItemAmountOf(_batchAmount.text);
      final ready =
          _batchTypeId != null &&
          _batchEffectiveFrom != null &&
          amount != null &&
          !amount.isNaN &&
          amount > 0;
      final count = ready ? _selectedEmployees.length : 0;
      return (count: count, total: count * (ready ? amount : 0));
    }
    var count = 0;
    var total = 0.0;
    for (final line in _lines) {
      final amount = employeePayItemAmountOf(line.amount.text);
      if (line.employeeId != null &&
          line.typeId != null &&
          line.effectiveFrom != null &&
          amount != null &&
          !amount.isNaN &&
          amount > 0) {
        count++;
        total += amount;
      }
    }
    return (count: count, total: total);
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
              icon: Icons.group_add_rounded,
              title: 'Bulk Assign ${_config.title}',
              onClose: () => Navigator.pop(context),
            ),
            _buildBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final provider = context.watch<EmployeePayItemFormProvider>();
    final theme = Theme.of(context);
    final summary = _summary();

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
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

          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                avatar: const Icon(Icons.groups_2_outlined, size: 18),
                showCheckmark: false,
                label: const Text('Batch Assign'),
                selected: _mode == _Mode.batch,
                onSelected: (_) => setState(() => _mode = _Mode.batch),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.checklist_rounded, size: 18),
                showCheckmark: false,
                label: const Text('Line Items'),
                selected: _mode == _Mode.lines,
                onSelected: (_) => setState(() => _mode = _Mode.lines),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_mode == _Mode.batch)
            ..._batchFields(provider)
          else
            ..._lineFields(provider),

          if (provider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                provider.error!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),

          if (summary.count > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                color: context.statusColors.fill(StatusTone.info),
              ),
              child: Row(
                spacing: 8,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: context.statusColors.text(StatusTone.info),
                  ),
                  Expanded(
                    child: Text(
                      'Ready to assign ${summary.count} '
                      '${_config.lowerSingular}${summary.count == 1 ? '' : 's'}.',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Text(
                    'Total: ${formatSalaryTypeAmount(summary.total)}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: summary.count == 0 ? null : _submit,
            icon: const Icon(Icons.save_rounded),
            label: Text(
              summary.count == 0
                  ? 'Assign ${_config.singular}s'
                  : 'Assign ${summary.count} ${_config.singular}'
                        '${summary.count == 1 ? '' : 's'}',
            ),
          ),
        ],
      ),
    );
  }

  bool _loading(EmployeePayItemFormProvider provider) =>
      provider.status == DataUiStatus.initial ||
      provider.status == DataUiStatus.loading;

  // ── Batch ─────────────────────────────────────────────────────────────────

  List<Widget> _batchFields(EmployeePayItemFormProvider provider) {
    final loading = _loading(provider);
    return [
      EntityFilterDropdown<EmployeePayItemTypeOption>(
        isRequired: true,
        label: _config.typeLabel,
        icon: _config.typeIcon,
        defaultValue: 'Select ${_config.typeLabel}',
        items: provider.types,
        displayText: (t) => t.label,
        idOf: (t) => t.id,
        selectedId: _batchTypeId,
        searchController: _batchTypeSearch,
        isLoading: loading,
        hasMore: provider.typesHasMore,
        isLoadingMore: provider.typesLoadingMore,
        onLoadMore: provider.loadMoreTypes,
        onChanged: (id) {
          setState(() => _batchTypeId = id as int?);
          _batchTypeSearch.clear();
        },
      ),
      const SizedBox(height: 16),

      CustomTextFormField(
        isRequired: true,
        controller: _batchFrom,
        label: 'Effective From',
        hint: 'Select date',
        isReadOnly: true,
        suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        onTap: _pickBatchFrom,
      ),
      const SizedBox(height: 16),

      CustomTextFormField(
        isRequired: true,
        controller: _batchAmount,
        label: 'Amount (৳)',
        hint: '0.00',
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [InputFormatting.toDecimalPlaces()],
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),

      MultiSelectSearchableDropdown<EmployeePayItemEmployeeOption>(
        label: 'Select Employees',
        icon: Icons.groups_2_outlined,
        isRequired: true,
        hint: 'Search by name or ID…',
        searchHint: 'Search by name or ID…',
        options: provider.employees,
        selectedItems: _selectedEmployees,
        idOf: (e) => e.employeeId,
        chipLabel: (e) => e.fullName.isEmpty ? e.employeeId : e.fullName,
        isLoading: loading,
        hasMore: provider.employeesHasMore,
        isLoadingMore: provider.employeesLoadingMore,
        searchController: _batchEmployeeSearch,
        onLoadMore: provider.loadMoreEmployees,
        onChanged: (next) => setState(() {
          _selectedEmployees
            ..clear()
            ..addAll(next);
        }),
        optionBuilder: (context, employee, selected) =>
            _EmployeeOption(employee: employee),
      ),
    ];
  }

  // ── Line items ────────────────────────────────────────────────────────────

  List<Widget> _lineFields(EmployeePayItemFormProvider provider) {
    return [
      for (var i = 0; i < _lines.length; i++) ...[
        _LineCard(
          key: ObjectKey(_lines[i]),
          index: i,
          line: _lines[i],
          config: _config,
          provider: provider,
          loading: _loading(provider),
          canRemove: _lines.length > 1,
          onChanged: () => setState(() {}),
          onPickDate: () => _pickLineFrom(_lines[i]),
          onRemove: () => _removeLine(_lines[i]),
        ),
        const SizedBox(height: 12),
      ],
      OutlinedButton.icon(
        onPressed: _addLine,
        icon: const Icon(Icons.add_circle_outline_rounded),
        label: const Text('Add Another Row'),
      ),
    ];
  }
}

/// An employee in the multi-select's open panel: the name and ID, then the
/// designation and department.
class _EmployeeOption extends StatelessWidget {
  final EmployeePayItemEmployeeOption employee;

  const _EmployeeOption({required this.employee});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meta = [
      employee.designationName,
      employee.departmentName,
    ].whereType<String>().where((part) => part.isNotEmpty).join(' • ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            employee.label,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          if (meta.isNotEmpty) Text(meta, style: textTheme.labelMedium),
        ],
      ),
    );
  }
}

/// One row of the line-items mode.
class _LineCard extends StatelessWidget {
  final int index;
  final _Line line;
  final EmployeePayItemConfig config;
  final EmployeePayItemFormProvider provider;
  final bool loading;
  final bool canRemove;
  final VoidCallback onChanged;
  final VoidCallback onPickDate;
  final VoidCallback onRemove;

  const _LineCard({
    super.key,
    required this.index,
    required this.line,
    required this.config,
    required this.provider,
    required this.loading,
    required this.canRemove,
    required this.onChanged,
    required this.onPickDate,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Row ${index + 1}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove row',
                color: AppTheme.dangerColor,
                onPressed: canRemove ? onRemove : null,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          _RowEmployeePicker(
            provider: provider,
            controller: line.employeeSearch,
            selectedId: line.employeeId,
            loading: loading,
            onChanged: (id) {
              line.employeeId = id;
              onChanged();
            },
          ),
          const SizedBox(height: 12),
          EntityFilterDropdown<EmployeePayItemTypeOption>(
            isRequired: true,
            isDense: true,
            label: config.typeLabel,
            icon: config.typeIcon,
            defaultValue: 'Select ${config.typeLabel}',
            items: provider.types,
            displayText: (t) => t.label,
            idOf: (t) => t.id,
            selectedId: line.typeId,
            searchController: line.typeSearch,
            // The shared list is what is loaded so far; a type beyond the first
            // page is reached with Load More.
            filterLocally: true,
            isLoading: loading,
            hasMore: provider.typesHasMore,
            isLoadingMore: provider.typesLoadingMore,
            onLoadMore: provider.loadMoreTypes,
            onChanged: (id) {
              line.typeId = id as int?;
              line.typeSearch.clear();
              onChanged();
            },
          ),
          const SizedBox(height: 12),
          CustomTextFormField(
            isRequired: true,
            controller: line.from,
            label: 'Effective From',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: onPickDate,
          ),
          const SizedBox(height: 12),
          CustomTextFormField(
            isRequired: true,
            controller: line.amount,
            label: 'Amount (৳)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
            onChanged: (_) => onChanged(),
          ),
        ],
      ),
    );
  }
}

/// The employee dropdown of a line. Every row searches on its own: typing in one
/// must not change the options another is showing, so a search keeps its results
/// in this widget and an empty box falls back to the sheet's first page.
class _RowEmployeePicker extends StatefulWidget {
  final EmployeePayItemFormProvider provider;
  final TextEditingController controller;
  final String? selectedId;
  final bool loading;
  final ValueChanged<String?> onChanged;

  const _RowEmployeePicker({
    required this.provider,
    required this.controller,
    required this.selectedId,
    required this.loading,
    required this.onChanged,
  });

  @override
  State<_RowEmployeePicker> createState() => _RowEmployeePickerState();
}

class _RowEmployeePickerState extends State<_RowEmployeePicker> {
  final PagedOptionList<EmployeePayItemEmployeeOption> _results =
      PagedOptionList();
  Timer? _debounce;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onSearchText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSearchText);
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchText() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      final text = widget.controller.text.trim();
      if (text.isEmpty) {
        _results.reset();
        setState(() => _searching = false);
        return;
      }
      _searching = true;
      await _results.search(text, widget.provider.fetchEmployees, _refresh);
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    return EntityFilterDropdown<EmployeePayItemEmployeeOption>(
      isRequired: true,
      isDense: true,
      label: 'Employee',
      icon: Icons.person_outline_rounded,
      defaultValue: 'Select Employee',
      items: _searching ? _results.items : provider.employees,
      displayText: (e) => e.label,
      idOf: (e) => e.employeeId,
      selectedId: widget.selectedId,
      searchController: widget.controller,
      isLoading: widget.loading,
      hasMore: _searching ? _results.hasMore : provider.employeesHasMore,
      isLoadingMore: _searching
          ? _results.isLoadingMore
          : provider.employeesLoadingMore,
      onLoadMore: _searching
          ? () => _results.loadMore(provider.fetchEmployees, _refresh)
          : provider.loadMoreEmployees,
      onChanged: (id) {
        widget.onChanged(id as String?);
        widget.controller.clear();
      },
    );
  }
}
