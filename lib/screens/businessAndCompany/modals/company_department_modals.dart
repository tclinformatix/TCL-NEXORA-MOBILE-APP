import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/businessCompany/company_department_models.dart';
import '../../../providers/businessCompanyProviders/company_department_options.dart';
import '../../../repositories/businessCompanyRepositories/company_department_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_department_utils.dart';

// ── What one department's fields hold ─────────────────────────────────────────

/// The fields of one department being created or edited: the text controllers
/// and what was picked (as whole objects, so a pick survives the picker's list
/// being replaced by a search). The create form owns one; each row of the bulk
/// create form owns its own. The company is the host's, not the draft's.
class DepartmentDraft {
  /// `CompanyDepartment.name` is a `CharField(max_length=100)`.
  static const int nameMaxLength = 100;

  final TextEditingController name = TextEditingController();
  final TextEditingController prefix = TextEditingController(text: '0');
  final TextEditingController description = TextEditingController();

  DepartmentLocationOption? location;
  DepartmentParentOption? parent;
  List<DepartmentTypeChoice> types = [];

  DepartmentDraft();

  /// Seeds the edit form from the record. The picked location, parent and types
  /// are built from their ids and names: the pickers' first pages may not carry
  /// them. `department_type` and `department_type_names` are two reads of one
  /// relation with no ordering of their own, so they are paired by index only
  /// when the lengths match; otherwise a type is named by its id.
  factory DepartmentDraft.fromDetails(CompanyDepartmentDetailModel details) {
    final draft = DepartmentDraft()
      ..name.text = details.name
      ..prefix.text = details.departmentIdPrefix.isEmpty
          ? '0'
          : details.departmentIdPrefix
      ..description.text = details.description;

    final locationId = details.locationId;
    if (locationId != null) {
      draft.location = DepartmentLocationOption(
        id: locationId,
        name: details.locationName.isEmpty
            ? 'Location #$locationId'
            : details.locationName,
      );
    }
    final parentId = details.parentDepartmentId;
    if (parentId != null) {
      draft.parent = DepartmentParentOption(
        id: parentId,
        name: details.parentDepartmentName.isEmpty
            ? 'Department #$parentId'
            : details.parentDepartmentName,
      );
    }
    final ids = details.departmentTypeIds;
    final names = details.departmentTypeNames;
    draft.types = [
      for (var i = 0; i < ids.length; i++)
        DepartmentTypeChoice(
          id: ids[i],
          name: names.length == ids.length
              ? names[i]
              : 'Department type #${ids[i]}',
        ),
    ];
    return draft;
  }

  /// Another company's locations, departments and types do not apply.
  void clearScoped() {
    location = null;
    parent = null;
    types = [];
  }

  /// Nothing has been entered (the prefix still at its default of 0).
  bool get isBlank =>
      name.text.trim().isEmpty &&
      description.text.trim().isEmpty &&
      (prefix.text.trim().isEmpty || prefix.text.trim() == '0') &&
      location == null &&
      parent == null &&
      types.isEmpty;

  /// The first thing wrong with the draft, in the backend's terms, or null.
  /// [rowLabel] prefixes it in the bulk form ("Department #2: ").
  String? problem({String rowLabel = ''}) {
    final nameText = name.text.trim();
    if (nameText.isEmpty) return '${rowLabel}Please enter a department name';
    if (nameText.length < 2) {
      return '${rowLabel}The department name must be at least 2 characters';
    }
    final prefixText = prefix.text.trim();
    if (prefixText.isEmpty) {
      return '${rowLabel}Please enter the department ID prefix';
    }
    if (!isValidDepartmentIdPrefix(prefixText)) {
      return '${rowLabel}The department ID prefix must be a whole number '
          '(0 or more)';
    }
    if (types.isEmpty) {
      return '${rowLabel}Please select at least one department type';
    }
    return null;
  }

  CompanyDepartmentFormData toFormData(int companyId) =>
      CompanyDepartmentFormData(
        companyId: companyId,
        name: name.text.trim(),
        departmentIdPrefix: prefix.text.trim(),
        locationId: location?.id,
        parentDepartmentId: parent?.id,
        departmentTypeIds: [for (final t in types) t.id],
        description: description.text.trim(),
      );

  void dispose() {
    name.dispose();
    prefix.dispose();
    description.dispose();
  }
}

/// Debounces a picker's server-side search: a query is sent only when it
/// differs from the last one sent, so a pick (which clears the search box) does
/// not re-request the same page.
class _SearchDebouncer {
  static const Duration _delay = Duration(milliseconds: 500);

  final void Function(String query) onQuery;
  Timer? _timer;
  String _last = '';

  _SearchDebouncer(this.onQuery);

  void push(String value) {
    _timer?.cancel();
    _timer = Timer(_delay, () {
      final query = value.trim();
      if (query == _last) return;
      _last = query;
      onQuery(query);
    });
  }

  /// The lists were reloaded without a search, so the next query is new.
  void reset() {
    _timer?.cancel();
    _last = '';
  }

  void dispose() => _timer?.cancel();
}

// ── The fields ────────────────────────────────────────────────────────────────

/// A department's own fields — name, ID prefix, location, parent, types and
/// description — bound to a [DepartmentDraft]. It owns the company's option
/// lists (paged, server-searched, loaded in one request) and reloads them, and
/// clears what was picked from the old ones, when [companyId] changes. The
/// create form uses one, each row of the bulk create form another.
class DepartmentFieldsEditor extends StatefulWidget {
  final DepartmentDraft draft;
  final int? companyId;

  /// The department being edited, left out of the parent choices.
  final int? excludeDepartmentId;

  const DepartmentFieldsEditor({
    super.key,
    required this.draft,
    required this.companyId,
    this.excludeDepartmentId,
  });

  @override
  State<DepartmentFieldsEditor> createState() => _DepartmentFieldsEditorState();
}

class _DepartmentFieldsEditorState extends State<DepartmentFieldsEditor> {
  late final CompanyDepartmentOptions _options;

  final _locationSearch = TextEditingController();
  final _parentSearch = TextEditingController();
  final _typeSearch = TextEditingController();

  late final _locationDebouncer = _SearchDebouncer(
    (q) => _options.searchLocations(q),
  );
  late final _parentDebouncer = _SearchDebouncer(
    (q) => _options.searchParentDepartments(q),
  );
  late final _typeDebouncer = _SearchDebouncer(
    (q) => _options.searchDepartmentTypes(q),
  );

  DepartmentDraft get _draft => widget.draft;

  @override
  void initState() {
    super.initState();
    _options = CompanyDepartmentOptions(
      repository: context.read<CompanyDepartmentRepository>(),
      notify: () {
        if (mounted) setState(() {});
      },
    );
    _locationSearch.addListener(
      () => _locationDebouncer.push(_locationSearch.text),
    );
    _parentSearch.addListener(() => _parentDebouncer.push(_parentSearch.text));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void didUpdateWidget(DepartmentFieldsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.companyId != widget.companyId) {
      _draft.clearScoped();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  @override
  void dispose() {
    _options.reset();
    _locationDebouncer.dispose();
    _parentDebouncer.dispose();
    _typeDebouncer.dispose();
    _locationSearch.dispose();
    _parentSearch.dispose();
    _typeSearch.dispose();
    super.dispose();
  }

  Future<void> _load() {
    _locationDebouncer.reset();
    _parentDebouncer.reset();
    _typeDebouncer.reset();
    return _options.load(widget.companyId, {
      DepartmentOptionList.locations,
      DepartmentOptionList.parentDepartments,
      DepartmentOptionList.departmentTypes,
    });
  }

  bool get _loading => _options.status == DataUiStatus.loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasCompany = widget.companyId != null;

    // A picked location or parent the (searched) first page does not carry must
    // still resolve, so the field shows it instead of falling back to its hint.
    final locations = List<DepartmentLocationOption>.from(
      _options.locations.items,
    );
    final pickedLocation = _draft.location;
    if (pickedLocation != null &&
        !locations.any((l) => l.id == pickedLocation.id)) {
      locations.insert(0, pickedLocation);
    }
    final parents = [
      for (final p in _options.parentDepartments.items)
        if (p.id != widget.excludeDepartmentId) p,
    ];
    final pickedParent = _draft.parent;
    if (pickedParent != null && !parents.any((p) => p.id == pickedParent.id)) {
      parents.insert(0, pickedParent);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextFormField(
          isRequired: true,
          controller: _draft.name,
          label: 'Department Name',
          hint: 'e.g. Software Engineering',
          inputFormatters: [
            LengthLimitingTextInputFormatter(DepartmentDraft.nameMaxLength),
          ],
        ),
        const SizedBox(height: 16),

        CustomTextFormField(
          isRequired: true,
          controller: _draft.prefix,
          label: 'Department ID Prefix',
          hint: 'e.g. 101 or 0',
          textInputType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Numeric prefix used for generating Employee IDs.',
            style: theme.textTheme.labelLarge,
          ),
        ),
        const SizedBox(height: 16),

        EntityFilterDropdown<DepartmentLocationOption>(
          label: 'Location',
          icon: Icons.location_on_outlined,
          defaultValue: 'No Location (Optional)',
          enabled: hasCompany,
          items: locations,
          displayText: (l) => l.label,
          idOf: (l) => l.id,
          selectedId: _draft.location?.id,
          searchController: _locationSearch,
          isLoading: _loading,
          hasMore: _options.locations.hasMore,
          isLoadingMore: _options.locations.isLoadingMore,
          onLoadMore: _options.loadMoreLocations,
          onChanged: (value) {
            setState(() {
              _draft.location = locations
                  .where((l) => l.id == value)
                  .firstOrNull;
            });
            _locationSearch.clear();
          },
        ),
        const SizedBox(height: 16),

        EntityFilterDropdown<DepartmentParentOption>(
          label: 'Parent Department',
          icon: Icons.account_tree_outlined,
          defaultValue: 'No Parent Department (Optional)',
          enabled: hasCompany,
          items: parents,
          displayText: (p) => p.locationName.isEmpty
              ? p.label
              : '${p.label} · ${p.locationName}',
          idOf: (p) => p.id,
          selectedId: _draft.parent?.id,
          searchController: _parentSearch,
          isLoading: _loading,
          hasMore: _options.parentDepartments.hasMore,
          isLoadingMore: _options.parentDepartments.isLoadingMore,
          onLoadMore: _options.loadMoreParentDepartments,
          onChanged: (value) {
            setState(() {
              _draft.parent = parents.where((p) => p.id == value).firstOrNull;
            });
            _parentSearch.clear();
          },
        ),
        const SizedBox(height: 16),

        MultiSelectSearchableDropdown<DepartmentTypeChoice>(
          label: 'Department Types',
          isRequired: true,
          icon: Icons.folder_copy_outlined,
          hint: 'Select department types…',
          searchHint: 'Search department types…',
          enabled: hasCompany,
          isLoading: _loading,
          options: _options.departmentTypes.items,
          selectedItems: _draft.types,
          idOf: (t) => t.id,
          chipLabel: (t) => t.name,
          searchController: _typeSearch,
          onSearchChanged: _typeDebouncer.push,
          hasMore: _options.departmentTypes.hasMore,
          isLoadingMore: _options.departmentTypes.isLoadingMore,
          onLoadMore: _options.loadMoreDepartmentTypes,
          optionBuilder: (context, type, _) =>
              Text(type.name, style: theme.textTheme.bodySmall),
          onChanged: (value) => setState(() => _draft.types = value),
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

        CustomTextFormField(
          controller: _draft.description,
          label: 'Description / Notes',
          hint: 'Department responsibilities, purpose or notes',
          minLines: 3,
          maxLines: 5,
        ),
      ],
    );
  }
}

// ── Create / edit ─────────────────────────────────────────────────────────────

/// The affiliated-company field the department forms share: pickable on
/// create, read-only when [enabled] is false (edit; a department never moves
/// company).
Widget _companyField({
  required List<CompanyDepartmentCompany> companies,
  required int? selectedId,
  required TextEditingController searchController,
  required bool enabled,
  required ValueChanged<int> onChanged,
}) {
  return CompanyFilterDropdown<CompanyDepartmentCompany>(
    label: 'Affiliated Company',
    isRequired: true,
    enabled: enabled,
    items: companies,
    displayText: (c) => c.name,
    idOf: (c) => c.id,
    selectedId: selectedId,
    searchController: searchController,
    filterLocally: true,
    onChanged: (value) {
      // A company is required, so clearing it keeps the current one.
      if (value != null) onChanged(value as int);
      searchController.clear();
    },
  );
}

/// Create and edit form for a company department. It validates locally and pops
/// a [CompanyDepartmentFormData]; the caller sends it
/// (`CompanyDepartmentProvider.createDepartment` /
/// `CompanyDepartmentDetailsProvider.updateDepartment`).
///
/// Create picks the company ([preselectedCompanyId] is the list's); edit shows
/// it read-only and seeds itself from [initial], the details record. Reads the
/// [CompanyDepartmentRepository] from the tree for its option lists.
class CompanyDepartmentFormModal extends StatefulWidget {
  final List<CompanyDepartmentCompany> companies;
  final int? preselectedCompanyId;
  final CompanyDepartmentDetailModel? initial;

  const CompanyDepartmentFormModal({
    super.key,
    required this.companies,
    this.preselectedCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<CompanyDepartmentFormModal> createState() =>
      _CompanyDepartmentFormModalState();
}

class _CompanyDepartmentFormModalState
    extends State<CompanyDepartmentFormModal> {
  late final DepartmentDraft _draft;
  final _companySearch = TextEditingController();

  int? _companyId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _draft = DepartmentDraft.fromDetails(initial);
      _companyId = initial.companyId;
    } else {
      _draft = DepartmentDraft();
      _companyId =
          widget.preselectedCompanyId ?? widget.companies.firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _draft.dispose();
    _companySearch.dispose();
    super.dispose();
  }

  void _submit() {
    final companyId = _companyId;
    if (companyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }
    final problem = _draft.problem();
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, _draft.toFormData(companyId));
  }

  @override
  Widget build(BuildContext context) {
    // The record's own company must resolve even if the list of companies no
    // longer carries it, so the read-only field still names it.
    final companies = List<CompanyDepartmentCompany>.from(widget.companies);
    final initial = widget.initial;
    if (initial != null && !companies.any((c) => c.id == initial.companyId)) {
      companies.insert(
        0,
        CompanyDepartmentCompany(
          id: initial.companyId,
          name: initial.companyName.isEmpty
              ? 'Company #${initial.companyId}'
              : initial.companyName,
        ),
      );
    }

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
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Company Department'
                  : 'Create Company Department',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _companyField(
                    companies: companies,
                    selectedId: _companyId,
                    searchController: _companySearch,
                    enabled: !widget.isEdit,
                    onChanged: (id) => setState(() => _companyId = id),
                  ),
                  const SizedBox(height: 16),

                  DepartmentFieldsEditor(
                    draft: _draft,
                    companyId: _companyId,
                    excludeDepartmentId: initial?.id,
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEdit ? 'Update Department' : 'Create Department',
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

// ── Bulk create ───────────────────────────────────────────────────────────────

/// Creates several departments of one company in one go (the web's "Bulk
/// Create"): a card per department with all of its fields, plus Add / Remove.
/// Pops a `List<CompanyDepartmentFormData>`; the caller sends it in one
/// all-or-nothing request. A row nothing was entered in is left out; a
/// half-filled one is named instead of being skipped silently.
class CompanyDepartmentBulkCreateModal extends StatefulWidget {
  final List<CompanyDepartmentCompany> companies;
  final int? preselectedCompanyId;

  const CompanyDepartmentBulkCreateModal({
    super.key,
    required this.companies,
    this.preselectedCompanyId,
  });

  @override
  State<CompanyDepartmentBulkCreateModal> createState() =>
      _CompanyDepartmentBulkCreateModalState();
}

class _BulkRow {
  final int key;
  final DepartmentDraft draft = DepartmentDraft();

  _BulkRow(this.key);
}

class _CompanyDepartmentBulkCreateModalState
    extends State<CompanyDepartmentBulkCreateModal> {
  final _companySearch = TextEditingController();
  final List<_BulkRow> _rows = [];
  int _nextKey = 0;
  int? _companyId;

  @override
  void initState() {
    super.initState();
    _companyId =
        widget.preselectedCompanyId ?? widget.companies.firstOrNull?.id;
    _rows
      ..add(_BulkRow(_nextKey++))
      ..add(_BulkRow(_nextKey++));
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.draft.dispose();
    }
    _companySearch.dispose();
    super.dispose();
  }

  void _addRow() => setState(() => _rows.add(_BulkRow(_nextKey++)));

  void _removeRow(_BulkRow row) {
    if (_rows.length <= 1) return;
    setState(() => _rows.remove(row));
    // The editor under the row is gone with it; its draft goes after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.draft.dispose());
  }

  void _submit() {
    final companyId = _companyId;
    if (companyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }

    final departments = <CompanyDepartmentFormData>[];
    for (var i = 0; i < _rows.length; i++) {
      final draft = _rows[i].draft;
      if (draft.isBlank) continue;
      final problem = draft.problem(rowLabel: 'Department #${i + 1}: ');
      if (problem != null) {
        CustomToast.showToast(problem, type: ToastType.warning);
        return;
      }
      departments.add(draft.toFormData(companyId));
    }
    if (departments.isEmpty) {
      CustomToast.showToast(
        'Please fill in at least one department',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, departments);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filled = _rows.where((r) => !r.draft.isBlank).length;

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
              icon: Icons.library_add_outlined,
              title: 'Bulk Create Departments',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Every department below is created for the same company. '
                    'If any one is refused, none is created.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),

                  _companyField(
                    companies: widget.companies,
                    selectedId: _companyId,
                    searchController: _companySearch,
                    enabled: true,
                    onChanged: (id) => setState(() => _companyId = id),
                  ),
                  const SizedBox(height: 16),

                  for (var i = 0; i < _rows.length; i++) ...[
                    _rowCard(theme, i, _rows[i]),
                    const SizedBox(height: 12),
                  ],

                  OutlinedButton.icon(
                    onPressed: _addRow,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Another Department'),
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      filled == 0
                          ? 'Create Departments'
                          : 'Create $filled '
                                '${filled == 1 ? 'Department' : 'Departments'}',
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

  Widget _rowCard(ThemeData theme, int index, _BulkRow row) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.primaryColor.withAlpha(60)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Department #${index + 1}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_rows.length > 1)
                IconButton(
                  tooltip: 'Remove Department #${index + 1}',
                  onPressed: () => _removeRow(row),
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppTheme.dangerColor,
                ),
            ],
          ),
          const SizedBox(height: 8),
          DepartmentFieldsEditor(
            key: ValueKey(row.key),
            draft: row.draft,
            companyId: _companyId,
          ),
        ],
      ),
    );
  }
}
