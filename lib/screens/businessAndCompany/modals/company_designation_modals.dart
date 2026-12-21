import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/company_designation_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_designation_utils.dart';

// ── What one designation's fields hold ────────────────────────────────────────

/// The fields of one designation being created or edited: the text controllers
/// and the two role switches. The create form owns one; each row of the bulk
/// create form owns its own. The company is the host's, not the draft's.
class DesignationDraft {
  /// `Designation.title` is a `CharField(max_length=100)`.
  static const int titleMaxLength = 100;

  final TextEditingController title = TextEditingController();
  final TextEditingController weight = TextEditingController(text: '0');
  final TextEditingController description = TextEditingController();

  bool isManagement = false;
  bool isExecutive = false;

  DesignationDraft();

  /// Seeds the edit form from the record.
  factory DesignationDraft.fromDetails(CompanyDesignationDetailModel details) {
    return DesignationDraft()
      ..title.text = details.title
      ..weight.text = details.designationWeight.toString()
      ..description.text = details.description
      ..isManagement = details.isManagement
      ..isExecutive = details.isExecutive;
  }

  /// Nothing has been entered (the weight still at its default of 0).
  bool get isBlank =>
      title.text.trim().isEmpty &&
      description.text.trim().isEmpty &&
      (weight.text.trim().isEmpty || weight.text.trim() == '0') &&
      !isManagement &&
      !isExecutive;

  /// The first thing wrong with the draft, in the backend's terms, or null.
  /// [rowLabel] prefixes it in the bulk form ("Designation #2: ").
  String? problem({String rowLabel = ''}) {
    final titleText = title.text.trim();
    if (titleText.isEmpty) return '${rowLabel}Please enter a designation title';
    if (titleText.length < 2) {
      return '${rowLabel}The designation title must be at least 2 characters';
    }
    final weightText = weight.text.trim();
    if (weightText.isEmpty || !isValidDesignationWeight(weightText)) {
      return '${rowLabel}The hierarchy weight must be a whole number (0 or '
          'more)';
    }
    return null;
  }

  CompanyDesignationFormData toFormData(int companyId) =>
      CompanyDesignationFormData(
        companyId: companyId,
        title: title.text.trim(),
        designationWeight: int.tryParse(weight.text.trim()) ?? 0,
        isManagement: isManagement,
        isExecutive: isExecutive,
        description: description.text.trim(),
      );

  void dispose() {
    title.dispose();
    weight.dispose();
    description.dispose();
  }
}

// ── The fields ────────────────────────────────────────────────────────────────

/// A designation's own fields — title, hierarchy weight, the two role switches
/// and the description — bound to a [DesignationDraft]. The create form uses
/// one, each row of the bulk create form another.
class DesignationFieldsEditor extends StatefulWidget {
  final DesignationDraft draft;

  const DesignationFieldsEditor({super.key, required this.draft});

  @override
  State<DesignationFieldsEditor> createState() =>
      _DesignationFieldsEditorState();
}

class _DesignationFieldsEditorState extends State<DesignationFieldsEditor> {
  DesignationDraft get _draft => widget.draft;

  Widget _roleSwitch({
    required Key key,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    return SwitchListTile.adaptive(
      key: key,
      dense: true,
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: Text(
        title,
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(subtitle, style: theme.textTheme.labelLarge),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // The switches are ListTiles, which paint on the nearest Material: a
    // bulk-create row puts a coloured box between them and the sheet's, which
    // would hide their ink (and trips a debug assertion).
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomTextFormField(
            isRequired: true,
            controller: _draft.title,
            label: 'Designation Title',
            hint: 'e.g. Senior Software Engineer',
            inputFormatters: [
              LengthLimitingTextInputFormatter(DesignationDraft.titleMaxLength),
            ],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _draft.weight,
            label: 'Hierarchy Weight',
            hint: 'e.g. 10',
            textInputType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'A higher weight is more senior (e.g. Lead = 10, Mid = 4, '
              'Junior = 1).',
              style: theme.textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 8),

          _roleSwitch(
            key: const ValueKey('designation-is-management'),
            title: 'Management Role',
            subtitle: 'Manages people or a function.',
            value: _draft.isManagement,
            onChanged: (v) => setState(() => _draft.isManagement = v),
          ),
          _roleSwitch(
            key: const ValueKey('designation-is-executive'),
            title: 'Executive Role',
            subtitle: 'Part of the executive leadership.',
            value: _draft.isExecutive,
            onChanged: (v) => setState(() => _draft.isExecutive = v),
          ),
          const SizedBox(height: 8),

          CustomTextFormField(
            controller: _draft.description,
            label: 'Description / Job Responsibilities',
            hint: 'Responsibilities, qualifications or organisational notes',
            minLines: 3,
            maxLines: 5,
          ),
        ],
      ),
    );
  }
}

// ── Create / edit ─────────────────────────────────────────────────────────────

/// The affiliated-company field the designation forms share: pickable on
/// create, read-only when [enabled] is false (edit; a designation never moves
/// company).
Widget _companyField({
  required List<CompanyDesignationCompany> companies,
  required int? selectedId,
  required TextEditingController searchController,
  required bool enabled,
  required ValueChanged<int> onChanged,
}) {
  return CompanyFilterDropdown<CompanyDesignationCompany>(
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

/// Create and edit form for a company designation. It validates locally and
/// pops a [CompanyDesignationFormData]; the caller sends it
/// (`CompanyDesignationProvider.createDesignation` /
/// `CompanyDesignationDetailsProvider.updateDesignation`).
///
/// Create picks the company ([preselectedCompanyId] is the list's); edit shows
/// it read-only and seeds itself from [initial], the details record.
class CompanyDesignationFormModal extends StatefulWidget {
  final List<CompanyDesignationCompany> companies;
  final int? preselectedCompanyId;
  final CompanyDesignationDetailModel? initial;

  const CompanyDesignationFormModal({
    super.key,
    required this.companies,
    this.preselectedCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<CompanyDesignationFormModal> createState() =>
      _CompanyDesignationFormModalState();
}

class _CompanyDesignationFormModalState
    extends State<CompanyDesignationFormModal> {
  late final DesignationDraft _draft;
  final _companySearch = TextEditingController();

  int? _companyId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _draft = DesignationDraft.fromDetails(initial);
      _companyId = initial.companyId;
    } else {
      _draft = DesignationDraft();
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
    final companies = List<CompanyDesignationCompany>.from(widget.companies);
    final initial = widget.initial;
    if (initial != null && !companies.any((c) => c.id == initial.companyId)) {
      companies.insert(
        0,
        CompanyDesignationCompany(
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
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Company Designation'
                  : 'Create Company Designation',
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

                  DesignationFieldsEditor(draft: _draft),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEdit
                          ? 'Update Designation'
                          : 'Create Designation',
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

/// Creates several designations of one company in one go (the web's "Bulk
/// Create"): a card per designation with all of its fields, plus Add / Remove.
/// Pops a `List<CompanyDesignationFormData>`; the caller sends it in one
/// all-or-nothing request. A row nothing was entered in is left out; a
/// half-filled one is named instead of being skipped silently.
class CompanyDesignationBulkCreateModal extends StatefulWidget {
  final List<CompanyDesignationCompany> companies;
  final int? preselectedCompanyId;

  const CompanyDesignationBulkCreateModal({
    super.key,
    required this.companies,
    this.preselectedCompanyId,
  });

  @override
  State<CompanyDesignationBulkCreateModal> createState() =>
      _CompanyDesignationBulkCreateModalState();
}

class _BulkRow {
  final int key;
  final DesignationDraft draft = DesignationDraft();

  _BulkRow(this.key);
}

class _CompanyDesignationBulkCreateModalState
    extends State<CompanyDesignationBulkCreateModal> {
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

    final designations = <CompanyDesignationFormData>[];
    for (var i = 0; i < _rows.length; i++) {
      final draft = _rows[i].draft;
      if (draft.isBlank) continue;
      final problem = draft.problem(rowLabel: 'Designation #${i + 1}: ');
      if (problem != null) {
        CustomToast.showToast(problem, type: ToastType.warning);
        return;
      }
      designations.add(draft.toFormData(companyId));
    }
    if (designations.isEmpty) {
      CustomToast.showToast(
        'Please fill in at least one designation',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, designations);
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
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.library_add_outlined,
              title: 'Bulk Create Designations',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Every designation below is created for the same company. '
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
                    label: const Text('Add Another Designation'),
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      filled == 0
                          ? 'Create Designations'
                          : 'Create $filled '
                                '${filled == 1 ? 'Designation' : 'Designations'}',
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
                  'Designation #${index + 1}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_rows.length > 1)
                IconButton(
                  tooltip: 'Remove Designation #${index + 1}',
                  onPressed: () => _removeRow(row),
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppTheme.dangerColor,
                ),
            ],
          ),
          const SizedBox(height: 8),
          DesignationFieldsEditor(key: ValueKey(row.key), draft: row.draft),
        ],
      ),
    );
  }
}
