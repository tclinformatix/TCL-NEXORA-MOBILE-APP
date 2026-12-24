import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/offboarding_common_models.dart';
import '../../../models/offboarding/offboarding_policy_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Create / edit form for a notice-period policy (Resignation Policy and
/// Termination Policy share it). It validates locally and pops an
/// [OffboardingPolicyFormData]; the caller sends it.
///
/// A policy has a name (at most 30 characters, unique within the company), the
/// days of notice it asks for (0–365) and optional notes. Creating also picks the
/// company (starting on the list's; one company can't be changed). An edit
/// ([initial]) shows the company read-only — a policy can't move to another.
class OffboardingPolicyFormModal extends StatefulWidget {
  /// "Resignation Policy" / "Termination Policy".
  final String policyTitle;
  final List<OffboardingCompanyModel> companies;
  final int? defaultCompanyId;
  final OffboardingPolicyModel? initial;

  const OffboardingPolicyFormModal({
    super.key,
    required this.policyTitle,
    this.companies = const [],
    this.defaultCompanyId,
    this.initial,
  });

  @override
  State<OffboardingPolicyFormModal> createState() =>
      _OffboardingPolicyFormModalState();
}

class _OffboardingPolicyFormModalState
    extends State<OffboardingPolicyFormModal> {
  static const int _nameMaxLength = 30;
  static const int _descriptionMaxLength = 1000;

  final _nameController = TextEditingController();
  final _daysController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();

  int? _companyId;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    if (record == null) {
      _companyId = widget.defaultCompanyId;
      _daysController.text = '30';
    } else {
      _companyId = record.companyId;
      _nameController.text = record.name;
      _daysController.text = record.days.toString();
      _descriptionController.text = record.description ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _daysController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final days = int.tryParse(_daysController.text.trim());
    final description = _descriptionController.text.trim();

    String? problem;
    if (_companyId == null) {
      problem = 'Please select a company';
    } else if (name.isEmpty) {
      problem = 'Please enter the notice period name';
    } else if (days == null || days < 0 || days > offboardingMaxNoticeDays) {
      problem =
          'The notice period must be between 0 and $offboardingMaxNoticeDays days';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(
      context,
      OffboardingPolicyFormData(
        companyId: _companyId!,
        name: name,
        days: days!,
        description: description.isEmpty ? null : description,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.initial;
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
                  ? 'Edit ${widget.policyTitle}'
                  : 'New ${widget.policyTitle}',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (record != null)
                    _ReadOnlyCompany(name: record.companyName)
                  else
                    CompanyFilterDropdown<OffboardingCompanyModel>(
                      isRequired: true,
                      items: widget.companies,
                      displayText: (c) => c.name,
                      idOf: (c) => c.id,
                      selectedId: _companyId,
                      searchController: _companySearchController,
                      filterLocally: true,
                      onChanged: (id) =>
                          setState(() => _companyId = id as int?),
                    ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Notice Period Name',
                    hint: 'e.g. Standard Notice Period',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _daysController,
                    label: 'Notice Period (Days)',
                    hint: 'e.g. 30',
                    textInputType: TextInputType.number,
                    inputFormatters: [
                      InputFormatting.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description (optional)',
                    hint: 'Conditions, terms or guidelines',
                    minLines: 3,
                    maxLines: 5,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_descriptionMaxLength),
                    ],
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      _isEdit ? Icons.save_rounded : Icons.add_rounded,
                    ),
                    label: Text(_isEdit ? 'Save Changes' : 'Create Policy'),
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

/// The company of an edited policy: shown, never changed.
class _ReadOnlyCompany extends StatelessWidget {
  final String name;

  const _ReadOnlyCompany({required this.name});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: context.statusColors.fill(StatusTone.neutral),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text('Company', style: textTheme.labelMedium),
          Text(
            name.isEmpty ? '—' : name,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
