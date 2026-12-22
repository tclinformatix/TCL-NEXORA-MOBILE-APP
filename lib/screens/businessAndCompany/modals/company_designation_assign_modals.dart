import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/businessCompany/company_designation_models.dart';
import '../../../providers/businessCompanyProviders/company_designation_options.dart';
import '../../../repositories/businessCompanyRepositories/company_designation_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_designation_utils.dart';

// ── Assign ────────────────────────────────────────────────────────────────────

/// What the assign sheet hands back: who is given which designation.
class DesignationAssignRequest {
  final int designationId;
  final List<String> employeeIds;

  const DesignationAssignRequest({
    required this.designationId,
    required this.employeeIds,
  });
}

/// Gives a company's active employees a designation (the web's "Bulk Assign";
/// one employee is just a selection of one). Pops a [DesignationAssignRequest];
/// the caller sends it.
///
/// The designation is fixed when the sheet opens from a designation's own page
/// ([designationId] / [designationTitle]) and chosen otherwise (a paged,
/// server-searched list of the company's designations). The employees are the
/// company's too, searched and paged on the server. Each employee option says
/// what they hold now, so replacing someone's designation is no surprise.
/// Reads the [CompanyDesignationRepository] from the tree.
class CompanyDesignationAssignModal extends StatefulWidget {
  final int companyId;
  final String? companyName;
  final int? designationId;
  final String? designationTitle;

  const CompanyDesignationAssignModal({
    super.key,
    required this.companyId,
    this.companyName,
    this.designationId,
    this.designationTitle,
  });

  bool get isDesignationFixed => designationId != null;

  @override
  State<CompanyDesignationAssignModal> createState() =>
      _CompanyDesignationAssignModalState();
}

class _CompanyDesignationAssignModalState
    extends State<CompanyDesignationAssignModal> {
  static const Duration _searchDelay = Duration(milliseconds: 500);

  late final CompanyDesignationOptions _options;

  final _designationSearch = TextEditingController();
  final _employeeSearch = TextEditingController();

  Timer? _designationDebounce;
  Timer? _employeeDebounce;
  String _lastDesignationQuery = '';
  String _lastEmployeeQuery = '';

  CompanyDesignationListItem? _designation;
  List<DesignationEmployeeOption> _employees = [];

  @override
  void initState() {
    super.initState();
    _options = CompanyDesignationOptions(
      repository: context.read<CompanyDesignationRepository>(),
      notify: () {
        if (mounted) setState(() {});
      },
    );
    _designationSearch.addListener(_onDesignationSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _options.load(widget.companyId, {
        DesignationOptionList.employees,
      }, withDesignations: !widget.isDesignationFixed);
    });
  }

  @override
  void dispose() {
    _options.reset();
    _designationDebounce?.cancel();
    _employeeDebounce?.cancel();
    _designationSearch.dispose();
    _employeeSearch.dispose();
    super.dispose();
  }

  /// A query is sent only when it differs from the last one, so a pick (which
  /// clears the box) does not re-request the same page.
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
    final designationId = widget.designationId ?? _designation?.id;
    if (designationId == null) {
      CustomToast.showToast(
        'Please select a designation',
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
      DesignationAssignRequest(
        designationId: designationId,
        employeeIds: [for (final e in _employees) e.employeeId],
      ),
    );
  }

  bool get _loading => _options.status == DataUiStatus.loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final designations = _options.designations.items;
    final picked = _designation;
    final designationItems = [
      if (picked != null && !designations.any((d) => d.id == picked.id)) picked,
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
                    ' chosen here are given the designation, replacing the '
                    'one they hold now.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),

                  if (widget.isDesignationFixed)
                    _FixedDesignation(
                      title: widget.designationTitle ?? 'Designation',
                    )
                  else
                    EntityFilterDropdown<CompanyDesignationListItem>(
                      label: 'Designation',
                      isRequired: true,
                      icon: Icons.badge_outlined,
                      defaultValue: 'Select Designation',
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
                  const SizedBox(height: 16),

                  MultiSelectSearchableDropdown<DesignationEmployeeOption>(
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
                        DesignationEmployeeOptionRow(employee: employee),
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

/// The designation the sheet was opened from, shown read-only.
class _FixedDesignation extends StatefulWidget {
  final String title;

  const _FixedDesignation({required this.title});

  @override
  State<_FixedDesignation> createState() => _FixedDesignationState();
}

class _FixedDesignationState extends State<_FixedDesignation> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.title,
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
      label: 'Designation',
      enabled: false,
      prefixIcon: const Icon(Icons.badge_outlined),
    );
  }
}

/// One employee in the assign picker: name and ID, then what they hold now
/// (their designation and department, or "No designation").
class DesignationEmployeeOptionRow extends StatelessWidget {
  final DesignationEmployeeOption employee;

  const DesignationEmployeeOptionRow({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = employee.designationTitle.isEmpty
        ? 'No designation'
        : employee.designationTitle;
    final subtitle = [
      now,
      if (employee.departmentName.isNotEmpty) employee.departmentName,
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

/// Asks before taking [employees] out of [designationTitle]. True when
/// confirmed. They are left without a designation (not given another).
Future<bool> confirmRemoveDesignationEmployees(
  BuildContext context, {
  required List<DesignationEmployee> employees,
  required String designationTitle,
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
            'They will lose the $designationTitle designation and be left '
            'without one.',
        isContentBoxed: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              designationEmployeeCountLabel(employees.length),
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

/// Assigning and removing work employee by employee: the call goes through
/// while some are left alone. When any were, lists them with the reason;
/// nothing is shown otherwise. [outcome] completes "n of m …" ("were not
/// assigned", "could not be removed").
Future<void> showDesignationSkippedEmployees(
  BuildContext context, {
  required String title,
  required String outcome,
  required DesignationEmployeeActionResult result,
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
                '$outcome:',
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
