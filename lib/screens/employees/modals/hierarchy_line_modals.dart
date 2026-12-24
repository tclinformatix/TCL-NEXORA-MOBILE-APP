import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_hierarchy_models.dart';
import '../../../providers/employeeProviders/hierarchy_form_provider.dart';
import '../../../providers/leaveManagementProviders/paged_option_list.dart';
import '../../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

// The sheets that change reporting lines: add or edit one, assign a manager to
// many employees, and move a leaver's direct reports to someone else. Each
// validates what it can locally and pops its payload; the caller sends it
// (`HierarchyLinesProvider`).

/// What the reassign sheet pops: whose reports move and to whom (null leaves them
/// without a manager).
class HierarchyReassignRequest {
  final String fromManagerId;
  final String? toManagerId;

  const HierarchyReassignRequest({
    required this.fromManagerId,
    this.toManagerId,
  });
}

// ── Shared pieces ───────────────────────────────────────────────────────────

/// The company's employees as a single-select dropdown that searches the server.
/// Every picker keeps its own search results, so typing in one cannot change the
/// options another is showing; an empty search falls back to the sheet's first
/// page.
class HierarchyEmployeePicker extends StatefulWidget {
  final HierarchyFormProvider provider;
  final TextEditingController searchController;
  final String label;
  final String defaultValue;
  final IconData icon;
  final bool isRequired;
  final bool enabled;
  final String? selectedId;

  /// An employee the first page may not hold (the one being edited), so a
  /// selection made from outside the dropdown still shows.
  final HierarchyEmployeeOption? pinned;
  final ValueChanged<String?> onChanged;

  const HierarchyEmployeePicker({
    super.key,
    required this.provider,
    required this.searchController,
    required this.label,
    required this.defaultValue,
    required this.selectedId,
    required this.onChanged,
    this.icon = Icons.person_outline_rounded,
    this.isRequired = false,
    this.enabled = true,
    this.pinned,
  });

  @override
  State<HierarchyEmployeePicker> createState() =>
      _HierarchyEmployeePickerState();
}

class _HierarchyEmployeePickerState extends State<HierarchyEmployeePicker> {
  final PagedOptionList<HierarchyEmployeeOption> _results = PagedOptionList();
  Timer? _debounce;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    widget.searchController.addListener(_onSearchText);
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_onSearchText);
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchText() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      final text = widget.searchController.text.trim();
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
    final base = _searching ? _results.items : provider.employees;
    final pinned = widget.pinned;
    final items =
        pinned == null || base.any((e) => e.employeeId == pinned.employeeId)
        ? base
        : [pinned, ...base];
    return EntityFilterDropdown<HierarchyEmployeeOption>(
      isRequired: widget.isRequired,
      enabled: widget.enabled,
      label: widget.label,
      icon: widget.icon,
      defaultValue: widget.defaultValue,
      items: items,
      displayText: (e) => e.label,
      idOf: (e) => e.employeeId,
      selectedId: widget.selectedId,
      searchController: widget.searchController,
      isLoading:
          provider.status == DataUiStatus.initial ||
          provider.status == DataUiStatus.loading,
      hasMore: _searching ? _results.hasMore : provider.employeesHasMore,
      isLoadingMore: _searching
          ? _results.isLoadingMore
          : provider.employeesLoadingMore,
      onLoadMore: _searching
          ? () => _results.loadMore(provider.fetchEmployees, _refresh)
          : provider.loadMoreEmployees,
      onChanged: (id) {
        widget.onChanged(id as String?);
        widget.searchController.clear();
      },
    );
  }
}

/// The frame every sheet here shares: the header and a padded body under it.
class _SheetFrame extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SheetFrame({
    required this.icon,
    required this.title,
    required this.children,
  });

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
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: children),
            ),
          ],
        ),
      ),
    );
  }
}

/// The company the sheet works in, read-only: a reporting line belongs to its
/// employee's company, so the sheet is opened on the company the list is on.
class _CompanyField extends StatefulWidget {
  final List<EmployeeCompanyOption> companies;
  final int companyId;

  const _CompanyField({required this.companies, required this.companyId});

  @override
  State<_CompanyField> createState() => _CompanyFieldState();
}

class _CompanyFieldState extends State<_CompanyField> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompanyFilterDropdown<EmployeeCompanyOption>(
      items: widget.companies,
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: widget.companyId,
      searchController: _search,
      filterLocally: true,
      enabled: false,
      onChanged: (_) {},
    );
  }
}

const _lineRule =
    'An employee can report to several managers, one per level. Every one of '
    'them becomes an approver of the employee\'s leave and loan requests, in '
    'level order. Mark the line of record as primary.';

Widget _note(String message) =>
    OutlinedInfoCard(icon: Icons.info_outline_rounded, message: message);

// ── Add / edit ──────────────────────────────────────────────────────────────

/// Adds a reporting line, or edits one when [line] is given (the employee is then
/// fixed: a different employee is a different line). Pops the body for
/// `create/` / `update/`.
class HierarchyLineFormModal extends StatelessWidget {
  final EmployeeHierarchyRepository repository;
  final int companyId;
  final List<EmployeeCompanyOption> companies;
  final HierarchyLine? line;

  const HierarchyLineFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.companies = const [],
    this.line,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          HierarchyFormProvider(repository: repository, companyId: companyId)
            ..load(),
      child: _LineForm(companies: companies, companyId: companyId, line: line),
    );
  }
}

class _LineForm extends StatefulWidget {
  final List<EmployeeCompanyOption> companies;
  final int companyId;
  final HierarchyLine? line;

  const _LineForm({
    required this.companies,
    required this.companyId,
    required this.line,
  });

  @override
  State<_LineForm> createState() => _LineFormState();
}

class _LineFormState extends State<_LineForm> {
  final _level = TextEditingController(text: '1');
  final _from = TextEditingController();
  final _employeeSearch = TextEditingController();
  final _managerSearch = TextEditingController();

  String? _employeeId;
  String? _managerId;
  bool _isPrimary = false;
  bool _isActive = true;
  DateTime? _effectiveFrom;

  HierarchyLine? get _line => widget.line;
  bool get _isEdit => _line != null;

  @override
  void initState() {
    super.initState();
    final line = _line;
    if (line == null) return;
    _employeeId = line.employeeId;
    _managerId = line.managerId;
    _level.text = '${line.hierarchyLevel}';
    _isPrimary = line.isPrimary;
    _isActive = line.isActive;
    _effectiveFrom = line.effectiveFrom;
    final from = line.effectiveFrom;
    _from.text = from == null ? '' : employeeApiDate(from);
  }

  @override
  void dispose() {
    _level.dispose();
    _from.dispose();
    _employeeSearch.dispose();
    _managerSearch.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _effectiveFrom ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _effectiveFrom = picked;
      _from.text = employeeApiDate(picked);
    });
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final level = int.tryParse(_level.text.trim());
    if (_employeeId == null) return _warn('Please select an employee');
    if (level == null || level < 1) {
      return _warn('Hierarchy level must be at least 1');
    }
    if (_managerId != null && _managerId == _employeeId) {
      return _warn('An employee cannot report to themselves');
    }
    final from = _effectiveFrom;
    Navigator.pop(context, <String, dynamic>{
      'employee': _employeeId,
      'manager': _managerId,
      'hierarchy_level': level,
      'is_primary': _isPrimary,
      'is_active': _isActive,
      'effective_from': from == null ? null : employeeApiDate(from),
    });
  }

  HierarchyEmployeeOption? _pinned(String? id, String? name) => id == null
      ? null
      : HierarchyEmployeeOption(
          employeeId: id,
          firstName: name ?? '',
          middleName: '',
          lastName: '',
        );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyFormProvider>();
    final line = _line;
    return _SheetFrame(
      icon: Icons.account_tree_rounded,
      title: _isEdit ? 'Edit Reporting Line' : 'Add Reporting Line',
      children: [
        _CompanyField(companies: widget.companies, companyId: widget.companyId),
        const SizedBox(height: 16),
        _note(_lineRule),
        const SizedBox(height: 16),
        HierarchyEmployeePicker(
          provider: provider,
          searchController: _employeeSearch,
          label: 'Employee',
          defaultValue: 'Select Employee',
          isRequired: true,
          enabled: !_isEdit,
          selectedId: _employeeId,
          pinned: _pinned(line?.employeeId, line?.employeeName),
          onChanged: (id) => setState(() => _employeeId = id),
        ),
        const SizedBox(height: 16),
        HierarchyEmployeePicker(
          provider: provider,
          searchController: _managerSearch,
          label: 'Reports To',
          defaultValue: 'No manager',
          icon: Icons.supervisor_account_outlined,
          selectedId: _managerId,
          pinned: _pinned(line?.managerId, line?.managerName),
          onChanged: (id) => setState(() => _managerId = id),
        ),
        const SizedBox(height: 4),
        Text(
          'Leave empty for a top-level employee with no manager.',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          isRequired: true,
          controller: _level,
          label: 'Hierarchy Level',
          hint: '1',
          textInputType: TextInputType.number,
          inputFormatters: [InputFormatting.digitsOnly],
        ),
        const SizedBox(height: 4),
        Text(
          '1 is the direct line manager. Higher numbers escalate above them.',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          controller: _from,
          label: 'Effective From',
          hint: 'Select date',
          isReadOnly: true,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          onTap: _pickDate,
        ),
        const SizedBox(height: 16),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Primary line manager'),
          value: _isPrimary,
          onChanged: (value) => setState(() => _isPrimary = value),
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Active'),
          value: _isActive,
          onChanged: (value) => setState(() => _isActive = value),
        ),
        if (provider.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              provider.error!,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _submit,
          icon: Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
          label: Text(_isEdit ? 'Save Changes' : 'Create'),
        ),
      ],
    );
  }
}

// ── Bulk assign ─────────────────────────────────────────────────────────────

/// Gives one manager to several employees at once, at one level. Each employee's
/// line at that level is created or replaced; their other levels are left alone.
/// All or nothing on the server. Pops the `assignments` for `bulk-assign/`.
class HierarchyBulkAssignModal extends StatelessWidget {
  final EmployeeHierarchyRepository repository;
  final int companyId;
  final List<EmployeeCompanyOption> companies;

  const HierarchyBulkAssignModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.companies = const [],
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          HierarchyFormProvider(repository: repository, companyId: companyId)
            ..load(),
      child: _BulkAssignForm(companies: companies, companyId: companyId),
    );
  }
}

class _BulkAssignForm extends StatefulWidget {
  final List<EmployeeCompanyOption> companies;
  final int companyId;

  const _BulkAssignForm({required this.companies, required this.companyId});

  @override
  State<_BulkAssignForm> createState() => _BulkAssignFormState();
}

class _BulkAssignFormState extends State<_BulkAssignForm> {
  final _level = TextEditingController(text: '1');
  final _managerSearch = TextEditingController();
  final _employeeSearch = TextEditingController();
  Timer? _employeeDebounce;

  String? _managerId;
  bool _isPrimary = true;
  final List<HierarchyEmployeeOption> _selected = [];

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controller.
    _employeeSearch.addListener(() {
      _employeeDebounce?.cancel();
      _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        context.read<HierarchyFormProvider>().searchEmployees(
          _employeeSearch.text,
        );
      });
    });
  }

  @override
  void dispose() {
    _level.dispose();
    _managerSearch.dispose();
    _employeeSearch.dispose();
    _employeeDebounce?.cancel();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final level = int.tryParse(_level.text.trim());
    if (_selected.isEmpty) return _warn('Please select at least one employee');
    if (level == null || level < 1) {
      return _warn('Hierarchy level must be at least 1');
    }
    if (_managerId != null &&
        _selected.any((e) => e.employeeId == _managerId)) {
      return _warn(
        'An employee cannot be their own manager. Remove them from the list.',
      );
    }
    Navigator.pop(context, <Map<String, dynamic>>[
      for (final employee in _selected)
        {
          'employee_id': employee.employeeId,
          'manager_id': _managerId,
          'hierarchy_level': level,
          'is_primary': _isPrimary,
        },
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyFormProvider>();
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final count = _selected.length;
    return _SheetFrame(
      icon: Icons.group_add_rounded,
      title: 'Bulk Assign Manager',
      children: [
        _CompanyField(companies: widget.companies, companyId: widget.companyId),
        const SizedBox(height: 16),
        _note(
          'Each employee\'s line at this level is created or replaced. Their '
          'other levels are left untouched, so existing secondary approvers stay '
          'in the chain. If any row is invalid, nothing is saved.',
        ),
        const SizedBox(height: 16),
        HierarchyEmployeePicker(
          provider: provider,
          searchController: _managerSearch,
          label: 'Manager',
          defaultValue: 'No manager',
          icon: Icons.supervisor_account_outlined,
          selectedId: _managerId,
          onChanged: (id) => setState(() => _managerId = id),
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          isRequired: true,
          controller: _level,
          label: 'Level',
          hint: '1',
          textInputType: TextInputType.number,
          inputFormatters: [InputFormatting.digitsOnly],
        ),
        const SizedBox(height: 16),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Primary line'),
          value: _isPrimary,
          onChanged: (value) => setState(() => _isPrimary = value),
        ),
        const SizedBox(height: 16),
        MultiSelectSearchableDropdown<HierarchyEmployeeOption>(
          label: 'Select Employees',
          icon: Icons.groups_2_outlined,
          isRequired: true,
          hint: 'Search by name or ID…',
          searchHint: 'Search by name or ID…',
          options: provider.employees,
          selectedItems: _selected,
          idOf: (e) => e.employeeId,
          chipLabel: (e) => e.fullName.isEmpty ? e.employeeId : e.fullName,
          isLoading: loading,
          hasMore: provider.employeesHasMore,
          isLoadingMore: provider.employeesLoadingMore,
          searchController: _employeeSearch,
          onLoadMore: provider.loadMoreEmployees,
          onChanged: (next) => setState(() {
            _selected
              ..clear()
              ..addAll(next);
          }),
          optionBuilder: (context, employee, selected) =>
              _EmployeeOption(employee: employee),
        ),
        if (provider.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              provider.error!,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: count == 0 ? null : _submit,
          icon: const Icon(Icons.group_add_rounded),
          label: Text(count == 0 ? 'Assign' : 'Assign ($count)'),
        ),
      ],
    );
  }
}

/// An employee in the multi-select's open panel: the name and ID, then the
/// designation and department.
class _EmployeeOption extends StatelessWidget {
  final HierarchyEmployeeOption employee;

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

// ── Reassign ────────────────────────────────────────────────────────────────

/// Moves every direct report of one manager to another: the leaver workflow. Only
/// direct reports move; the team below each keeps its manager. Pops a
/// [HierarchyReassignRequest].
class HierarchyReassignModal extends StatelessWidget {
  final EmployeeHierarchyRepository repository;
  final int companyId;
  final List<EmployeeCompanyOption> companies;

  /// The manager whose reports are moving, when the sheet is opened from a row of
  /// the integrity report.
  final HierarchyEmployeeOption? presetFromManager;

  const HierarchyReassignModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.companies = const [],
    this.presetFromManager,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          HierarchyFormProvider(repository: repository, companyId: companyId)
            ..load(),
      child: _ReassignForm(
        companies: companies,
        companyId: companyId,
        presetFromManager: presetFromManager,
      ),
    );
  }
}

class _ReassignForm extends StatefulWidget {
  final List<EmployeeCompanyOption> companies;
  final int companyId;
  final HierarchyEmployeeOption? presetFromManager;

  const _ReassignForm({
    required this.companies,
    required this.companyId,
    required this.presetFromManager,
  });

  @override
  State<_ReassignForm> createState() => _ReassignFormState();
}

class _ReassignFormState extends State<_ReassignForm> {
  final _fromSearch = TextEditingController();
  final _toSearch = TextEditingController();

  String? _fromId;
  String? _toId;
  bool _leaveUnassigned = false;

  @override
  void initState() {
    super.initState();
    _fromId = widget.presetFromManager?.employeeId;
  }

  @override
  void dispose() {
    _fromSearch.dispose();
    _toSearch.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    if (_fromId == null) {
      return _warn('Select the manager whose reports are moving');
    }
    if (!_leaveUnassigned && _toId == null) {
      return _warn(
        'Select the new manager, or choose to leave the reports unassigned',
      );
    }
    if (!_leaveUnassigned && _toId == _fromId) {
      return _warn('The new manager must be different from the current one');
    }
    Navigator.pop(
      context,
      HierarchyReassignRequest(
        fromManagerId: _fromId!,
        toManagerId: _leaveUnassigned ? null : _toId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyFormProvider>();
    final theme = Theme.of(context);
    return _SheetFrame(
      icon: Icons.swap_horiz_rounded,
      title: 'Reassign Direct Reports',
      children: [
        _CompanyField(companies: widget.companies, companyId: widget.companyId),
        const SizedBox(height: 16),
        _note(
          'Only direct reports move. Anyone reporting to them keeps their '
          'existing manager, so the shape of the team below is preserved.',
        ),
        const SizedBox(height: 16),
        HierarchyEmployeePicker(
          provider: provider,
          searchController: _fromSearch,
          label: 'Current Manager',
          defaultValue: 'Select the departing manager',
          icon: Icons.supervisor_account_outlined,
          isRequired: true,
          selectedId: _fromId,
          pinned: widget.presetFromManager,
          onChanged: (id) => setState(() => _fromId = id),
        ),
        const SizedBox(height: 16),
        HierarchyEmployeePicker(
          provider: provider,
          searchController: _toSearch,
          label: 'New Manager',
          defaultValue: 'Select the new manager',
          icon: Icons.person_add_alt_1_outlined,
          isRequired: !_leaveUnassigned,
          enabled: !_leaveUnassigned,
          selectedId: _toId,
          onChanged: (id) => setState(() => _toId = id),
        ),
        const SizedBox(height: 16),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Leave the reports with no manager for now'),
          value: _leaveUnassigned,
          onChanged: (value) => setState(() => _leaveUnassigned = value),
        ),

        if (_leaveUnassigned) ...[
          const SizedBox(height: 8),
          Text(
            'Their leave and loan requests will have no line-manager approver '
            'until a new manager is assigned.',
            style: theme.textTheme.labelLarge?.copyWith(
              color: context.statusColors.text(StatusTone.warning),
            ),
          ),
        ],

        if (provider.error != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              provider.error!,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],

        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.swap_horiz_rounded),
          label: const Text('Reassign'),
        ),
      ],
    );
  }
}
