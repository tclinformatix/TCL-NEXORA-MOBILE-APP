import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/salary/salary_grade_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_grade_utils.dart';

// ── Form (create / edit) ──────────────────────────────────────────────────────

/// Create and edit form for a salary grade. It validates locally and pops the
/// request payload; the caller sends it (`SalaryGradeProvider.create…` /
/// `update…`).
///
/// Edit seeds itself from [initial] — the list row, since there is no details
/// endpoint — and shows the company read-only: a grade cannot move companies
/// and the update payload does not carry one.
class SalaryGradeFormModal extends StatefulWidget {
  final List<SalaryGradeCompanyModel> companies;
  final int? defaultCompanyId;
  final SalaryGradeModel? initial;

  const SalaryGradeFormModal({
    super.key,
    required this.companies,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<SalaryGradeFormModal> createState() => _SalaryGradeFormModalState();
}

class _SalaryGradeFormModalState extends State<SalaryGradeFormModal> {
  static const int _nameMaxLength = 50;

  final _nameController = TextEditingController();
  final _minSalaryController = TextEditingController();
  final _maxSalaryController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();

  int? _selectedCompanyId;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    final grade = widget.initial;
    if (grade == null) {
      _selectedCompanyId = widget.defaultCompanyId;
    } else {
      _selectedCompanyId = grade.company?.id ?? widget.defaultCompanyId;
      _nameController.text = grade.gradeName;
      _minSalaryController.text = grade.minSalary.toStringAsFixed(2);
      _maxSalaryController.text = grade.maxSalary.toStringAsFixed(2);
      _descriptionController.text = grade.description;
      _isActive = grade.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _minSalaryController.dispose();
    _maxSalaryController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final minText = _minSalaryController.text.trim();
    final maxText = _maxSalaryController.text.trim();
    final min = double.tryParse(minText);
    final max = double.tryParse(maxText);

    if (!widget.isEdit && _selectedCompanyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a grade name');
      return;
    }
    if (min == null) {
      _warn('Please enter a valid minimum salary');
      return;
    }
    if (max == null) {
      _warn('Please enter a valid maximum salary');
      return;
    }
    if (max < min) {
      _warn('Maximum salary cannot be less than minimum salary');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'company': _selectedCompanyId,
      'grade_name': name,
      'min_salary': min.toStringAsFixed(2),
      'max_salary': max.toStringAsFixed(2),
      'description': _descriptionController.text.trim(),
      'is_active': _isActive,
    });
  }

  @override
  Widget build(BuildContext context) {
    // The grade's own company may not be among the user's companies; keep it
    // resolvable so the read-only field shows its name.
    final companyItems = List<SalaryGradeCompanyModel>.from(widget.companies);
    final ownCompany = widget.initial?.company;
    if (ownCompany != null && !companyItems.any((c) => c.id == ownCompany.id)) {
      companyItems.insert(0, ownCompany);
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
                  ? 'Edit Salary Grade'
                  : 'Create Salary Grade',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<SalaryGradeCompanyModel>(
                    isRequired: true,
                    enabled: !widget.isEdit,
                    items: companyItems,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: _selectedCompanyId,
                    searchController: _companySearchController,
                    filterLocally: true,
                    onChanged: (id) {
                      setState(() => _selectedCompanyId = id as int?);
                      _companySearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Grade Name',
                    hint: 'e.g. Senior Level, Grade A',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final minField = CustomTextFormField(
                        isRequired: true,
                        controller: _minSalaryController,
                        label: 'Minimum Salary (৳)',
                        hint: '0.00',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [InputFormatting.toDecimalPlaces()],
                      );
                      final maxField = CustomTextFormField(
                        isRequired: true,
                        controller: _maxSalaryController,
                        label: 'Maximum Salary (৳)',
                        hint: '0.00',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [InputFormatting.toDecimalPlaces()],
                      );

                      if (constraints.maxWidth > 500) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: minField),
                            const SizedBox(width: 16),
                            Expanded(child: maxField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          minField,
                          const SizedBox(height: 16),
                          maxField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional notes about this salary grade',
                    minLines: 3,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                    title: Text(salaryGradeStatusLabel(_isActive)),
                    subtitle: const Text(
                      'Active grades can be assigned to employees\' salaries.',
                    ),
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
                      widget.isEdit
                          ? 'Update Salary Grade'
                          : 'Create Salary Grade',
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

// ── Details (read-only) ───────────────────────────────────────────────────────

/// What the list row says about a grade. There is no details page or endpoint,
/// so this is everything there is to show; actions (edit, clone, delete) live
/// on the list card.
class SalaryGradeDetailsModal extends StatelessWidget {
  final SalaryGradeModel grade;

  const SalaryGradeDetailsModal({super.key, required this.grade});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final company = grade.company;
    final statusColor = salaryGradeStatusColor(grade.isActive);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.stacked_bar_chart_rounded,
              title: 'Salary Grade Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      if (grade.gradeCode.isNotEmpty)
                        GenericChip(
                          label: grade.gradeCode,
                          color: AppTheme.primaryColor,
                          fontSize: theme.textTheme.labelLarge?.fontSize,
                        ),
                      SolidColorChip(
                        label: salaryGradeStatusLabel(grade.isActive),
                        color: statusColor,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Text(
                    grade.gradeName,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  InfoCardDetailed(
                    icon: Icons.payments_outlined,
                    color: AppTheme.primaryColor,
                    title: 'Salary Range',
                    rows: [
                      InfoRow(
                        icon: Icons.south_rounded,
                        label: 'Minimum Salary',
                        value: formatSalaryAmount(grade.minSalary),
                      ),
                      InfoRow(
                        icon: Icons.north_rounded,
                        label: 'Maximum Salary',
                        value: formatSalaryAmount(grade.maxSalary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Grade Information',
                    rows: [
                      InfoRow(
                        icon: Icons.apartment_rounded,
                        label: 'Company',
                        value: _companyLabel(company),
                      ),
                      InfoRow(
                        icon: Icons.tag_rounded,
                        label: 'Grade Code',
                        value: grade.gradeCode.isEmpty ? '—' : grade.gradeCode,
                      ),
                      InfoRow(
                        icon: Icons.toggle_on_outlined,
                        label: 'Status',
                        value: salaryGradeStatusLabel(grade.isActive),
                      ),
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Created',
                        value: formatSalaryGradeDateTime(grade.createdAt),
                      ),
                      InfoRow(
                        icon: Icons.update_rounded,
                        label: 'Last Updated',
                        value: formatSalaryGradeDateTime(grade.updatedAt),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  InfoCardDetailed(
                    icon: Icons.notes_rounded,
                    color: Colors.blueGrey,
                    title: 'Description',
                    rows: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          grade.description.isEmpty
                              ? 'No description provided.'
                              : grade.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: grade.description.isEmpty
                                ? theme.textTheme.labelLarge?.color
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _companyLabel(SalaryGradeCompanyModel? company) {
    if (company == null) return '—';
    final shortName = company.shortName;
    if (shortName == null || shortName.isEmpty) return company.name;
    return '${company.name} ($shortName)';
  }
}
