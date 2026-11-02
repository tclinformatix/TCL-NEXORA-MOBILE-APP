import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/industry_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

// ── Details (read-only) ───────────────────────────────────────────────────────

/// Everything about an industry, description in full. There is no details
/// endpoint, so this shows what the list row carries; the actions (edit,
/// delete, history) live on the list card.
class IndustryDetailsModal extends StatelessWidget {
  final IndustryModel industry;

  /// The type's display label ("Information Technology" for `IT`).
  final String typeLabel;

  const IndustryDetailsModal({
    super.key,
    required this.industry,
    required this.typeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDescription = industry.description.isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.category_outlined,
              title: 'Industry Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GenericChip(
                      label: typeLabel,
                      color: AppTheme.primaryColor,
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                  ),
                  const SizedBox(height: 8),

                  Text(
                    industry.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Industry Information',
                    rows: [
                      InfoRow(
                        icon: Icons.business_rounded,
                        label: 'Name',
                        value: industry.name,
                      ),
                      InfoRow(
                        icon: Icons.category_outlined,
                        label: 'Industry Type',
                        value: typeLabel,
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
                              ? industry.description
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

/// Create and edit form for an industry. It validates locally and pops the
/// request payload; the caller sends it (`IndustryProvider.create…` /
/// `update…`).
///
/// Edit seeds itself from [initial] — the list row, since there is no details
/// endpoint.
class IndustryFormModal extends StatefulWidget {
  final List<IndustryTypeOption> industryTypes;
  final IndustryModel? initial;

  const IndustryFormModal({
    super.key,
    required this.industryTypes,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<IndustryFormModal> createState() => _IndustryFormModalState();
}

class _IndustryFormModalState extends State<IndustryFormModal> {
  /// `Industry.name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _typeSearchController = TextEditingController();

  String? _selectedType;

  @override
  void initState() {
    super.initState();
    final industry = widget.initial;
    if (industry != null) {
      _nameController.text = industry.name;
      _descriptionController.text = industry.description;
      _selectedType = industry.industryType.isEmpty
          ? null
          : industry.industryType;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _typeSearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      _warn('Please enter an industry name');
      return;
    }
    if (_selectedType == null) {
      _warn('Please select an industry type');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      'name': name,
      'industry_type': _selectedType,
      'description': _descriptionController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    // A type the industry already has but utils no longer lists must still
    // resolve, so the field shows it instead of falling back to its hint.
    final typeItems = List<IndustryTypeOption>.from(widget.industryTypes);
    final current = _selectedType;
    if (current != null && !typeItems.any((t) => t.value == current)) {
      typeItems.insert(0, IndustryTypeOption(current, current));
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
              title: widget.isEdit ? 'Edit Industry' : 'Create Industry',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Industry Name',
                    hint: 'e.g. Software Services',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<IndustryTypeOption>(
                    isRequired: true,
                    label: 'Industry Type',
                    icon: Icons.category_outlined,
                    defaultValue: 'Select Industry Type',
                    items: typeItems,
                    displayText: (t) => t.label,
                    idOf: (t) => t.value,
                    selectedId: _selectedType,
                    searchController: _typeSearchController,
                    filterLocally: true,
                    onChanged: (value) {
                      setState(() => _selectedType = value as String?);
                      _typeSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional notes about this industry',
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
                      widget.isEdit ? 'Update Industry' : 'Create Industry',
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
