import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/company_department_type_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_group_utils.dart';

// ── Details (read-only) ───────────────────────────────────────────────────────

/// Everything about a department type, description in full. There is no
/// details endpoint, so this shows what the list row carries; the actions
/// (edit, delete, history) live on the list card.
class DepartmentTypeDetailsModal extends StatelessWidget {
  final DepartmentTypeModel departmentType;

  const DepartmentTypeDetailsModal({super.key, required this.departmentType});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDescription = departmentType.description.trim().isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.folder_copy_outlined,
              title: 'Department Type Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (departmentType.companyName.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: GenericChip(
                        label: departmentType.companyName,
                        color: AppTheme.primaryColor,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  Text(
                    departmentType.departmentType,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Department Type Information',
                    rows: [
                      InfoRow(
                        icon: Icons.folder_copy_outlined,
                        label: 'Department Type',
                        value: departmentType.departmentType,
                      ),
                      InfoRow(
                        icon: Icons.business_rounded,
                        label: 'Affiliated Company',
                        value: departmentType.companyName.isEmpty
                            ? '—'
                            : departmentType.companyName,
                      ),
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Created',
                        value: formatCompanyGroupDateTime(
                          departmentType.createdAt,
                        ),
                      ),
                      InfoRow(
                        icon: Icons.update_rounded,
                        label: 'Last Updated',
                        value: formatCompanyGroupDateTime(
                          departmentType.updatedAt,
                        ),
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
                          hasDescription
                              ? departmentType.description
                              : 'No description provided.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hasDescription
                                ? null
                                : theme.textTheme.labelLarge?.color,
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
}

// ── Create / edit ─────────────────────────────────────────────────────────────

/// Create and edit form for a department type. It validates locally and pops a
/// [DepartmentTypeFormData]; the caller sends it
/// (`CompanyDepartmentTypeProvider.create…` / `update…`).
///
/// Create picks the company ([preselectedCompanyId] is the list's); edit shows
/// it read-only, since a type never moves to another company. Edit seeds itself
/// from [initial] — the list row, as there is no details endpoint.
class DepartmentTypeFormModal extends StatefulWidget {
  final List<DepartmentTypeCompany> companies;
  final int? preselectedCompanyId;
  final DepartmentTypeModel? initial;

  const DepartmentTypeFormModal({
    super.key,
    required this.companies,
    this.preselectedCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<DepartmentTypeFormModal> createState() =>
      _DepartmentTypeFormModalState();
}

class _DepartmentTypeFormModalState extends State<DepartmentTypeFormModal> {
  /// `DepartmentType.department_type` is a `CharField(max_length=50)`.
  static const int _nameMaxLength = 50;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearch = TextEditingController();

  int? _companyId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _nameController.text = initial.departmentType;
      _descriptionController.text = initial.description;
      _companyId = initial.companyId;
    } else {
      _companyId =
          widget.preselectedCompanyId ?? widget.companies.firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _companySearch.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final companyId = _companyId;
    final name = _nameController.text.trim();

    if (companyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a department type name');
      return;
    }
    if (name.length < 2) {
      _warn('The department type name must be at least 2 characters');
      return;
    }

    Navigator.pop(
      context,
      DepartmentTypeFormData(
        companyId: companyId,
        departmentType: name,
        description: _descriptionController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The record's own company must resolve even if the list of companies no
    // longer carries it, so the read-only field still names it.
    final companies = List<DepartmentTypeCompany>.from(widget.companies);
    final initial = widget.initial;
    if (initial != null && !companies.any((c) => c.id == initial.companyId)) {
      companies.insert(
        0,
        DepartmentTypeCompany(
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
                  ? 'Edit Department Type'
                  : 'Create Department Type',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<DepartmentTypeCompany>(
                    label: 'Affiliated Company',
                    isRequired: true,
                    enabled: !widget.isEdit,
                    items: companies,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: _companyId,
                    searchController: _companySearch,
                    filterLocally: true,
                    onChanged: (value) {
                      // A company is required, so clearing it keeps the
                      // current one.
                      if (value != null) {
                        setState(() => _companyId = value as int);
                      }
                      _companySearch.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Department Type',
                    hint: 'e.g. Engineering, Finance & Accounts, HR & Admin',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional notes about this department type',
                    minLines: 3,
                    maxLines: 5,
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
                          ? 'Update Department Type'
                          : 'Create Department Type',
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
