import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/tax_bracket_models.dart';
import '../../../models/payroll/tax_common_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/tax_utils.dart';

final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

// ── Form (create / edit) ──────────────────────────────────────────────────────

/// Create and edit form for a tax bracket. It validates locally and pops the
/// request payload; the caller sends it (`TaxBracketProvider.create…` /
/// `update…`).
///
/// Edit seeds itself from [initial] — the list row, which carries everything
/// the details endpoint would — and shows the company read-only (a bracket
/// does not move companies). The update payload still carries the company: the
/// backend only checks for overlapping brackets when it is given one.
class TaxBracketFormModal extends StatefulWidget {
  final List<TaxCompanyModel> companies;
  final int? defaultCompanyId;
  final TaxBracketModel? initial;

  const TaxBracketFormModal({
    super.key,
    required this.companies,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<TaxBracketFormModal> createState() => _TaxBracketFormModalState();
}

class _TaxBracketFormModalState extends State<TaxBracketFormModal> {
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _minController = TextEditingController();
  final _maxController = TextEditingController();
  final _rateController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _genderSearchController = TextEditingController();

  int? _selectedCompanyId;
  String? _gender;
  DateTime? _effectiveFrom;
  DateTime? _effectiveTo;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    final bracket = widget.initial;
    if (bracket == null) {
      _selectedCompanyId = widget.defaultCompanyId;
      _minController.text = '0.00';
    } else {
      _selectedCompanyId = bracket.companyId;
      _gender = bracket.gender;
      _nameController.text = bracket.bracketName;
      _minController.text = bracket.minAmount.toStringAsFixed(2);
      _maxController.text = bracket.maxAmount?.toStringAsFixed(2) ?? '';
      _rateController.text = bracket.taxRate.toStringAsFixed(2);
      _effectiveFrom = bracket.effectiveFrom;
      _effectiveTo = bracket.effectiveTo;
      _isActive = bracket.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _minController.dispose();
    _maxController.dispose();
    _rateController.dispose();
    _companySearchController.dispose();
    _genderSearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final min = double.tryParse(_minController.text.trim());
    final maxText = _maxController.text.trim();
    final max = double.tryParse(maxText);
    final rate = double.tryParse(_rateController.text.trim());
    final from = _effectiveFrom;
    final to = _effectiveTo;

    if (_selectedCompanyId == null) {
      _warn('Please select a company');
      return;
    }
    if (_gender == null) {
      _warn('Please select a gender');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a bracket name');
      return;
    }
    if (min == null) {
      _warn('Please enter a valid minimum amount');
      return;
    }
    if (maxText.isNotEmpty && max == null) {
      _warn('Please enter a valid maximum amount, or leave it empty');
      return;
    }
    if (max != null && min > max) {
      _warn('Minimum amount cannot be greater than maximum amount');
      return;
    }
    if (rate == null || rate < 0 || rate > 100) {
      _warn('Tax rate must be between 0 and 100');
      return;
    }
    if (from == null) {
      _warn('Please choose the date this bracket takes effect');
      return;
    }
    if (to != null && to.isBefore(from)) {
      _warn('Effective to date cannot be before the effective from date');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      'company': _selectedCompanyId,
      'gender': _gender,
      'bracket_name': name,
      'min_amount': min.toStringAsFixed(2),
      'max_amount': max?.toStringAsFixed(2),
      'tax_rate': rate.toStringAsFixed(2),
      'effective_from': _apiDate.format(from),
      'effective_to': to == null ? null : _apiDate.format(to),
      'is_active': _isActive,
    });
  }

  @override
  Widget build(BuildContext context) {
    // The bracket's own company may not be among the user's companies; keep it
    // resolvable so the read-only field shows its name.
    final companyItems = List<TaxCompanyModel>.from(widget.companies);
    final bracket = widget.initial;
    if (bracket != null &&
        !companyItems.any((c) => c.id == bracket.companyId)) {
      companyItems.insert(
        0,
        TaxCompanyModel(id: bracket.companyId, name: bracket.companyName),
      );
    }

    // A bracket whose gender the web never offers (`other`, …) keeps it.
    final genderItems = List<TaxBracketGenderOption>.from(
      TaxBracketGenderOption.all,
    );
    final currentGender = _gender;
    if (currentGender != null &&
        !genderItems.any((g) => g.value == currentGender)) {
      genderItems.add(
        TaxBracketGenderOption(
          currentGender,
          bracket?.genderLabel ?? currentGender,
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
              title: widget.isEdit ? 'Edit Tax Bracket' : 'Create Tax Bracket',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<TaxCompanyModel>(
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

                  EntityFilterDropdown<TaxBracketGenderOption>(
                    isRequired: true,
                    label: 'Gender',
                    icon: Icons.wc_rounded,
                    defaultValue: 'Select Gender',
                    items: genderItems,
                    displayText: (g) => g.label,
                    idOf: (g) => g.value,
                    selectedId: _gender,
                    searchController: _genderSearchController,
                    filterLocally: true,
                    onChanged: (value) {
                      setState(() => _gender = value as String?);
                      _genderSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Bracket Name',
                    hint: 'e.g. Next 100000',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _pair(
                    CustomTextFormField(
                      isRequired: true,
                      controller: _minController,
                      label: 'Min Amount (৳)',
                      hint: '0.00',
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [InputFormatting.toDecimalPlaces()],
                    ),
                    CustomTextFormField(
                      controller: _maxController,
                      label: 'Max Amount (৳)',
                      hint: 'Empty = no limit',
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [InputFormatting.toDecimalPlaces()],
                    ),
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _rateController,
                    label: 'Tax Rate (%)',
                    hint: 'e.g. 12.50',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [InputFormatting.toDecimalPlaces()],
                  ),
                  const SizedBox(height: 16),

                  _pair(
                    TaxDateField(
                      isRequired: true,
                      allowClear: false,
                      label: 'Effective From',
                      value: _effectiveFrom,
                      onChanged: (d) => setState(() => _effectiveFrom = d),
                    ),
                    TaxDateField(
                      label: 'Effective To',
                      value: _effectiveTo,
                      onChanged: (d) => setState(() => _effectiveTo = d),
                    ),
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                    title: Text(taxStatusLabel(_isActive)),
                    subtitle: const Text(
                      'Only active brackets are used to calculate tax, and a '
                      'new active bracket may not overlap another one for the '
                      'same gender.',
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
                          ? 'Update Tax Bracket'
                          : 'Create Tax Bracket',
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

  /// Two fields side by side when there is room, stacked on a phone.
  Widget _pair(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 500) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 16),
              Expanded(child: second),
            ],
          );
        }
        return Column(children: [first, const SizedBox(height: 16), second]);
      },
    );
  }
}

// ── Details (read-only) ───────────────────────────────────────────────────────

/// What the list row says about a bracket. The details endpoint answers the
/// same serializer, so there is nothing more to fetch; actions (edit, delete,
/// history) live on the list card.
class TaxBracketDetailsModal extends StatelessWidget {
  final TaxBracketModel bracket;

  const TaxBracketDetailsModal({super.key, required this.bracket});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.stacked_bar_chart_rounded,
              title: 'Tax Bracket Details',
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
                      GenericChip(
                        label: bracket.genderLabel,
                        color: AppTheme.primaryColor,
                        fontSize: chipSize,
                      ),
                      SolidColorChip(
                        label: taxStatusLabel(bracket.isActive),
                        color: taxStatusColor(bracket.isActive),
                        fontSize: chipSize,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Text(
                    bracket.bracketName,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  InfoCardDetailed(
                    icon: Icons.percent_rounded,
                    color: AppTheme.primaryColor,
                    title: 'Rate',
                    rows: [
                      InfoRow(
                        icon: Icons.south_rounded,
                        label: 'Min Amount',
                        value: formatTaxAmount(bracket.minAmount),
                      ),
                      InfoRow(
                        icon: Icons.north_rounded,
                        label: 'Max Amount',
                        value: bracket.maxAmount == null
                            ? 'Rest of income (no limit)'
                            : formatTaxAmount(bracket.maxAmount!),
                      ),
                      InfoRow(
                        icon: Icons.percent_rounded,
                        label: 'Tax Rate',
                        value: formatTaxPercent(bracket.taxRate),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Bracket Information',
                    rows: [
                      InfoRow(
                        icon: Icons.apartment_rounded,
                        label: 'Company',
                        value: bracket.companyName.isEmpty
                            ? '—'
                            : bracket.companyName,
                      ),
                      InfoRow(
                        icon: Icons.wc_rounded,
                        label: 'Gender',
                        value: bracket.genderLabel,
                      ),
                      InfoRow(
                        icon: Icons.toggle_on_outlined,
                        label: 'Status',
                        value: taxStatusLabel(bracket.isActive),
                      ),
                      InfoRow(
                        icon: Icons.event_available_outlined,
                        label: 'Effective From',
                        value: formatTaxDate(bracket.effectiveFrom),
                      ),
                      InfoRow(
                        icon: Icons.event_busy_outlined,
                        label: 'Effective To',
                        value: bracket.effectiveTo == null
                            ? 'No end date'
                            : formatTaxDate(bracket.effectiveTo),
                      ),
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Created',
                        value: formatTaxDateTime(bracket.createdAt),
                      ),
                      InfoRow(
                        icon: Icons.update_rounded,
                        label: 'Last Updated',
                        value: formatTaxDateTime(bracket.updatedAt),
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
