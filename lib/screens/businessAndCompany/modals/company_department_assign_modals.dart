import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/businessCompany/company_department_models.dart';
import '../../../providers/businessCompanyProviders/company_department_options.dart';
import '../../../repositories/businessCompanyRepositories/company_department_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_department_utils.dart';

// ── Assign ────────────────────────────────────────────────────────────────────

/// What the assign sheet hands back: who goes into which department, and
/// optionally the designation they take with the move.
class DepartmentAssignRequest {
  final int departmentId;
  final List<String> employeeIds;
  final int? designationId;

  const DepartmentAssignRequest({
    required this.departmentId,
    required this.employeeIds,
    this.designationId,
  });
}

/// Moves a company's active employees into a department (the web's "Bulk
/// Assign"; one employee is just a selection of one). Pops a
/// [DepartmentAssignRequest]; the caller sends it.
///
/// The department is fixed when the sheet opens from a department's own page
/// ([departmentId] / [departmentName]) and chosen otherwise (a paged,
/// server-searched list of the company's departments). Employees and
/// designations are the company's too — fetched together in one request, then
/// searched and paged one list at a time. The employee options say where each
/// person is now, so moving someone out of another department is no surprise.
/// Reads the [CompanyDepartmentRepository] from the tree.
class CompanyDepartmentAssignModal extends StatefulWidget {
  final int companyId;
  final String? companyName;
  final int? departmentId;
  final String? departmentName;

  const CompanyDepartmentAssignModal({
    super.key,
    required this.companyId,
    this.companyName,
    this.departmentId,
    this.departmentName,
  });

  bool get isDepartmentFixed => departmentId != null;

  @override
  State<CompanyDepartmentAssignModal> createState() =>
      _CompanyDepartmentAssignModalState();
}

class _CompanyDepartmentAssignModalState
    extends State<CompanyDepartmentAssignModal> {
  static const Duration _searchDelay = Duration(milliseconds: 500);

  late final CompanyDepartmentOptions _options;

  final _departmentSearch = TextEditingController();
  final _designationSearch = TextEditingController();
  final _employeeSearch = TextEditingController();

  Timer? _departmentDebounce;
  Timer? _designationDebounce;
  Timer? _employeeDebounce;
  String _lastDepartmentQuery = '';
  String _lastDesignationQuery = '';
  String _lastEmployeeQuery = '';

  DepartmentParentOption? _department;
  DepartmentDesignationOption? _designation;
  List<DepartmentEmployeeOption> _employees = [];

  @override
  void initState() {
    super.initState();
    _options = CompanyDepartmentOptions(
      repository: context.read<CompanyDepartmentRepository>(),
      notify: () {
        if (mounted) setState(() {});
      },
    );
    _departmentSearch.addListener(_onDepartmentSearch);
    _designationSearch.addListener(_onDesignationSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _options.load(widget.companyId, {
        DepartmentOptionList.employees,
        DepartmentOptionList.designations,
        if (!widget.isDepartmentFixed) DepartmentOptionList.parentDepartments,
      });
    });
  }

  @override
  void dispose() {
    _options.reset();
    _departmentDebounce?.cancel();
    _designationDebounce?.cancel();
    _employeeDebounce?.cancel();
    _departmentSearch.dispose();
    _designationSearch.dispose();
    _employeeSearch.dispose();
    super.dispose();
  }

  /// A query is sent only when it differs from the last one, so a pick (which
  /// clears the box) does not re-request the same page.
  void _onDepartmentSearch() {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(_searchDelay, () {
      final query = _departmentSearch.text.trim();
      if (query == _lastDepartmentQuery) return;
      _lastDepartmentQuery = query;
      _options.searchParentDepartments(query);
    });
  }

  void _onDesignationSearch() {
    _designationDebounce?.cancel();
    _designationDebounce = Timer(_searchDelay, () {
      final query = _designationSearch.text.trim();
      if (query == _lastDesignationQuery) return;
      _lastDesignationQuery = query;
      _options.searchDesignations(query);
    });
  }

  void _onEmployeeSearch(String value) {
    _employeeDebounce?.cancel();
    _employeeDebounce = Timer(_searchDelay, () {
      final query = value.trim();
      if (query == _lastEmployeeQuery) return;
      _lastEmployeeQuery = query;
      _options.searchEmployees(query);
    });
  }

  void _submit() {
    final departmentId = widget.departmentId ?? _department?.id;
    if (departmentId == null) {
      CustomToast.showToast(
        'Please select a department',
        type: ToastType.warning,
      );
      return;
    }
    if (_employees.isEmpty) {
      CustomToast.showToast(
        'Please select at least one employee',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(
      context,
      DepartmentAssignRequest(
        departmentId: departmentId,
        employeeIds: [for (final e in _employees) e.employeeId],
        designationId: _designation?.id,
      ),
    );
  }

  bool get _loading => _options.status == DataUiStatus.loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final departments = _options.parentDepartments.items;
    final designations = _options.designations.items;
    final pickedDepartment = _department;
    final departmentItems = [
      if (pickedDepartment != null &&
          !departments.any((d) => d.id == pickedDepartment.id))
        pickedDepartment,
      ...departments,
    ];
    final pickedDesignation = _designation;
    final designationItems = [
      if (pickedDesignation != null &&
          !designations.any((d) => d.id == pickedDesignation.id))
        pickedDesignation,
      ...designations,
    ];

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
              title: 'Assign Employees',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Employees${widget.companyName == null ? '' : ' of ${widget.companyName}'}'
                    ' chosen here are moved into the department, leaving any '
                    'department they are in now.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),

                  if (widget.isDepartmentFixed)
                    _FixedDepartment(
                      name: widget.departmentName ?? 'Department',
                    )
                  else
                    EntityFilterDropdown<DepartmentParentOption>(
                      label: 'Department',
                      isRequired: true,
                      icon: Icons.account_tree_outlined,
                      defaultValue: 'Select Department',
                      items: departmentItems,
                      displayText: (d) => d.locationName.isEmpty
                          ? d.label
                          : '${d.label} · ${d.locationName}',
                      idOf: (d) => d.id,
                      selectedId: _department?.id,
                      searchController: _departmentSearch,
                      isLoading: _loading,
                      hasMore: _options.parentDepartments.hasMore,
                      isLoadingMore: _options.parentDepartments.isLoadingMore,
                      onLoadMore: _options.loadMoreParentDepartments,
                      onChanged: (value) {
                        setState(() {
                          _department = departmentItems
                              .where((d) => d.id == value)
                              .firstOrNull;
                        });
                        _departmentSearch.clear();
                      },
                    ),
                  const SizedBox(height: 16),

                  MultiSelectSearchableDropdown<DepartmentEmployeeOption>(
                    label: 'Employees',
                    isRequired: true,
                    icon: Icons.people_outline_rounded,
                    hint: 'Search by name or ID…',
                    searchHint: 'Search by name or ID…',
                    isLoading: _loading,
                    options: _options.employees.items,
                    selectedItems: _employees,
                    idOf: (e) => e.employeeId,
                    chipLabel: (e) =>
                        e.fullName.isEmpty ? e.employeeId : e.fullName,
                    searchController: _employeeSearch,
                    onSearchChanged: _onEmployeeSearch,
                    hasMore: _options.employees.hasMore,
                    isLoadingMore: _options.employees.isLoadingMore,
                    onLoadMore: _options.loadMoreEmployees,
                    optionBuilder: (context, employee, _) =>
                        DepartmentEmployeeOptionRow(employee: employee),
                    onChanged: (value) => setState(() => _employees = value),
                  ),
                  if (_options.status == DataUiStatus.error)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _options.error ?? 'Failed to load the options',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<DepartmentDesignationOption>(
                    label: 'Designation',
                    icon: Icons.badge_outlined,
                    defaultValue: 'Keep Current Designation (Optional)',
                    items: designationItems,
                    displayText: (d) => d.label,
                    idOf: (d) => d.id,
                    selectedId: _designation?.id,
                    searchController: _designationSearch,
                    isLoading: _loading,
                    hasMore: _options.designations.hasMore,
                    isLoadingMore: _options.designations.isLoadingMore,
                    onLoadMore: _options.loadMoreDesignations,
                    onChanged: (value) {
                      setState(() {
                        _designation = designationItems
                            .where((d) => d.id == value)
                            .firstOrNull;
                      });
                      _designationSearch.clear();
                    },
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.group_add_rounded),
                    label: Text(
                      _employees.isEmpty
                          ? 'Assign Employees'
                          : 'Assign ${_employees.length} '
                                '${_employees.length == 1 ? 'Employee' : 'Employees'}',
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

/// The department the sheet was opened from, shown read-only.
class _FixedDepartment extends StatefulWidget {
  final String name;

  const _FixedDepartment({required this.name});

  @override
  State<_FixedDepartment> createState() => _FixedDepartmentState();
}

class _FixedDepartmentState extends State<_FixedDepartment> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.name,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      controller: _controller,
      label: 'Department',
      enabled: false,
      prefixIcon: const Icon(Icons.account_tree_outlined),
    );
  }
}

/// One employee in the assign picker: name and ID, then where they are now
/// (their designation and department, or "No department").
class DepartmentEmployeeOptionRow extends StatelessWidget {
  final DepartmentEmployeeOption employee;

  const DepartmentEmployeeOptionRow({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final where = employee.departmentName.isEmpty
        ? 'No department'
        : employee.departmentName;
    final subtitle = [
      if (employee.designationTitle.isNotEmpty) employee.designationTitle,
      where,
    ].join(' • ');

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

/// Asks before taking [employees] out of [departmentName]. True when confirmed.
/// They are left without a department (not moved to another).
Future<bool> confirmRemoveDepartmentEmployees(
  BuildContext context, {
  required List<DepartmentEmployee> employees,
  required String departmentName,
  required bool isAll,
}) async {
  const shown = 5;
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      return ActionConfirmationDialog(
        icon: Icons.person_remove_alt_1_rounded,
        primaryColor: AppTheme.dangerColor,
        title: isAll ? 'Remove All Employees' : 'Remove Employees',
        subtitle:
            'They will be removed from $departmentName and left without a '
            'department.',
        isContentBoxed: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              departmentEmployeeCountLabel(employees.length),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            for (final e in employees.take(shown))
              Text(
                '${e.displayName} (${e.employeeId})',
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            if (employees.length > shown)
              Text(
                'and ${employees.length - shown} more',
                style: theme.textTheme.labelLarge,
              ),
          ],
        ),
        isIrreversible: false,
        confirmLabel: 'Remove',
        confirmIcon: Icons.person_remove_alt_1_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      );
    },
  );
  return confirmed == true;
}

// ── Skipped employees ─────────────────────────────────────────────────────────

/// `bulk-assign/` and `remove-employees/` work employee by employee: the call
/// succeeds while some are left alone. When any were, lists them with the
/// server's reason; nothing is shown otherwise.
Future<void> showDepartmentSkippedEmployees(
  BuildContext context, {
  required String title,
  required DepartmentEmployeeActionResult result,
}) async {
  if (!result.hasSkipped) return;
  await showAppDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      return AlertDialog(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                '${result.skipped.length} of ${result.totalRequested} '
                '${result.skipped.length == 1 ? 'was' : 'were'} left alone:',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              for (final e in result.skipped)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name.isEmpty
                            ? e.employeeId
                            : '${e.name} (${e.employeeId})',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (e.reason.isNotEmpty)
                        Text(e.reason, style: theme.textTheme.labelLarge),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      );
    },
  );
}
