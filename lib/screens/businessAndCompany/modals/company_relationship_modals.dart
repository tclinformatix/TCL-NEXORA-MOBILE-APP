import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/businessCompany/company_relationship_models.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_group_utils.dart';
import '../utils/company_relationship_utils.dart';

/// Create and edit form for a company relationship. It validates locally and
/// pops a [CompanyRelationshipFormData]; the caller sends it
/// (`createRelationship` / `updateRelationship`).
///
/// A live banner at the top draws what is being entered ("Source → Subsidiary
/// → Target"). Create picks the two companies; **edit shows them and does not
/// let them change** (the web's edit form does not either — to relate other
/// companies, make a new relationship). Edit seeds itself from [initial], the
/// details record, and keeps its own relationship type selectable even when the
/// options lack it.
///
/// The hosts hand over the options they loaded ([companies],
/// [relationshipTypes]).
class CompanyRelationshipFormModal extends StatefulWidget {
  final CompanyRelationshipDetailModel? initial;
  final List<CompanyRelationshipCompany> companies;
  final List<CompanyRelationshipChoice> relationshipTypes;

  /// The company a new relationship starts from (the list's selected one).
  final int? preselectedCompanyId;

  const CompanyRelationshipFormModal({
    super.key,
    this.initial,
    this.companies = const [],
    this.relationshipTypes = const [],
    this.preselectedCompanyId,
  });

  bool get isEdit => initial != null;

  @override
  State<CompanyRelationshipFormModal> createState() =>
      _CompanyRelationshipFormModalState();
}

class _CompanyRelationshipFormModalState
    extends State<CompanyRelationshipFormModal> {
  /// A new relationship starts as the web's does: a subsidiary.
  static const String _defaultType = 'SUBSIDIARY';

  final _ownership = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _description = TextEditingController();

  // Each searchable dropdown gets its own controller, owned by this State (see
  // `EntityFilterDropdown`): the pick is remembered against it.
  final _fromSearch = TextEditingController();
  final _toSearch = TextEditingController();
  final _typeSearch = TextEditingController();

  int? _fromId;
  int? _toId;
  String? _type;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    if (record != null) {
      _fromId = record.fromCompanyId == 0 ? null : record.fromCompanyId;
      _toId = record.toCompanyId == 0 ? null : record.toCompanyId;
      _type = record.relationshipType.isEmpty ? null : record.relationshipType;
      final stake = record.ownershipPercentage;
      _ownership.text = stake == null ? '' : _stakeText(stake);
      _startDate = record.startDate;
      _endDate = record.endDate;
      _start.text = _dateText(record.startDate);
      _end.text = _dateText(record.endDate);
      _description.text = record.description;
    } else {
      _fromId = widget.preselectedCompanyId ?? widget.companies.firstOrNull?.id;
      // The web starts the target on the first other company.
      _toId = widget.companies.where((c) => c.id != _fromId).firstOrNull?.id;
      _type = widget.relationshipTypes.any((t) => t.value == _defaultType)
          ? _defaultType
          : widget.relationshipTypes.firstOrNull?.value;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _ownership,
      _start,
      _end,
      _description,
      _fromSearch,
      _toSearch,
      _typeSearch,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The stake as typed: "51" for a whole number, "51.5" / "51.25" otherwise.
  static String _stakeText(double value) {
    final fixed = value.toStringAsFixed(2);
    if (fixed.endsWith('.00')) return fixed.substring(0, fixed.length - 3);
    return fixed.endsWith('0') ? fixed.substring(0, fixed.length - 1) : fixed;
  }

  static String _dateText(DateTime? date) =>
      date == null ? '' : formatCompanyGroupDate(date);

  // ── Dates ─────────────────────────────────────────────────────────────────

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final current = isStart ? _startDate : _endDate;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? DateTime(now.year, now.month, now.day),
      firstDate: DateTime(1900),
      // A relationship may be agreed, or run to, a date well ahead.
      lastDate: DateTime(now.year + 50, 12, 31),
    );
    if (picked == null || !mounted) return;
    _setDate(
      isStart: isStart,
      date: DateTime(picked.year, picked.month, picked.day),
    );
  }

  void _setDate({required bool isStart, required DateTime? date}) {
    setState(() {
      if (isStart) {
        _startDate = date;
        _start.text = _dateText(date);
      } else {
        _endDate = date;
        _end.text = _dateText(date);
      }
    });
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final fromId = _fromId;
    final toId = _toId;
    final type = _type;
    final stakeText = _ownership.text.trim();

    if (fromId == null) {
      _warn('Please select the source company');
      return;
    }
    if (toId == null) {
      _warn('Please select the target company');
      return;
    }
    if (fromId == toId) {
      _warn(
        'A company cannot have a relationship with itself. Choose a '
        'different target company',
      );
      return;
    }
    if (type == null) {
      _warn('Please select a relationship type');
      return;
    }
    if (!isValidOwnershipPercentage(stakeText)) {
      _warn('Ownership percentage must be between 0 and 100');
      return;
    }
    final start = _startDate;
    final end = _endDate;
    if (start != null && end != null && start.isAfter(end)) {
      _warn('End date cannot be earlier than the start date');
      return;
    }

    Navigator.pop(
      context,
      CompanyRelationshipFormData(
        fromCompanyId: fromId,
        toCompanyId: toId,
        relationshipType: type,
        ownershipPercentage: stakeText.isEmpty ? null : double.parse(stakeText),
        startDate: start,
        endDate: end,
        description: _description.text.trim(),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  static const Widget _gap = SizedBox(height: 16);

  String _companyName(int? id, String stored) {
    if (id == null) return '';
    final found = widget.companies.where((c) => c.id == id).firstOrNull;
    if (found != null) return found.name;
    return stored.isEmpty ? 'Company #$id' : stored;
  }

  String _companyShortName(int? id) =>
      widget.companies.where((c) => c.id == id).firstOrNull?.shortName ?? '';

  String _typeLabel() {
    final stored = _type;
    if (stored == null) return 'Select relationship type';
    final found = widget.relationshipTypes
        .where((t) => t.value == stored)
        .firstOrNull;
    if (found != null) return found.label;
    final initial = widget.initial;
    return initial != null &&
            initial.relationshipType == stored &&
            initial.typeLabel.isNotEmpty
        ? initial.typeLabel
        : stored;
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.initial;
    final stake = double.tryParse(_ownership.text.trim());
    final shownStake = stake != null && stake >= 0 && stake <= 100
        ? stake
        : null;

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
                  : Icons.add_link_rounded,
              title: widget.isEdit
                  ? 'Edit Company Relationship'
                  : 'Create Company Relationship',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyRelationshipFlow(
                    fromName: _companyName(
                      _fromId,
                      record?.fromCompanyName ?? '',
                    ),
                    toName: _companyName(_toId, record?.toCompanyName ?? ''),
                    fromShortName: _companyShortName(_fromId),
                    toShortName: _companyShortName(_toId),
                    type: _type ?? '',
                    typeLabel: _typeLabel(),
                    ownershipPercentage: shownStake,
                  ),
                  _gap,
                  if (!widget.isEdit) ...[_fromField(), _gap, _toField(), _gap],
                  _typeField(),
                  _gap,
                  CustomTextFormField(
                    controller: _ownership,
                    label: 'Ownership Percentage (%)',
                    hint: 'e.g. 51.00',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [ownershipPercentageFormatter],
                    onChanged: (_) => setState(() {}),
                  ),
                  _gap,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Expanded(child: _dateField(isStart: true)),
                      Expanded(child: _dateField(isStart: false)),
                    ],
                  ),
                  _gap,
                  CustomTextFormField(
                    controller: _description,
                    label: 'Relationship Notes / Agreement Details',
                    hint: 'Notes, contractual terms or partnership details',
                    minLines: 3,
                    maxLines: 5,
                    textInputType: TextInputType.multiline,
                  ),
                  _gap,
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEdit ? 'Save Changes' : 'Create Relationship',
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

  // ── Fields ────────────────────────────────────────────────────────────────

  Widget _dateField({required bool isStart}) {
    final controller = isStart ? _start : _end;
    final date = isStart ? _startDate : _endDate;
    return CustomTextFormField(
      controller: controller,
      label: isStart ? 'Start Date' : 'End Date',
      hint: 'Optional',
      isReadOnly: true,
      onTap: () => _pickDate(isStart: isStart),
      suffixIcon: date != null
          ? IconButton(
              tooltip: isStart ? 'Clear start date' : 'Clear end date',
              onPressed: () => _setDate(isStart: isStart, date: null),
              icon: const Icon(Icons.close_rounded, size: 18),
            )
          : const Icon(Icons.calendar_today_outlined, size: 18),
    );
  }

  /// Every company but [exclude]: a company cannot be related to itself, so the
  /// other end's pick is not offered.
  List<CompanyRelationshipCompany> _optionsWithout(int? exclude) => [
    for (final company in widget.companies)
      if (company.id != exclude) company,
  ];

  Widget _fromField() {
    return CompanyFilterDropdown<CompanyRelationshipCompany>(
      label: 'From Company (Source)',
      isRequired: true,
      defaultValue: 'Select Source Company',
      items: _optionsWithout(_toId),
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: _fromId,
      searchController: _fromSearch,
      filterLocally: true,
      onChanged: (value) {
        // A company is required, so clearing it keeps the current one.
        if (value != null) setState(() => _fromId = value as int);
        _fromSearch.clear();
      },
    );
  }

  Widget _toField() {
    return CompanyFilterDropdown<CompanyRelationshipCompany>(
      label: 'To Company (Target)',
      isRequired: true,
      defaultValue: 'Select Target Company',
      items: _optionsWithout(_fromId),
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: _toId,
      searchController: _toSearch,
      filterLocally: true,
      onChanged: (value) {
        if (value != null) setState(() => _toId = value as int);
        _toSearch.clear();
      },
    );
  }

  Widget _typeField() {
    final stored = _type;
    final items =
        stored != null &&
            !widget.relationshipTypes.any((t) => t.value == stored)
        ? [
            CompanyRelationshipChoice(stored, _typeLabel()),
            ...widget.relationshipTypes,
          ]
        : widget.relationshipTypes;

    return EntityFilterDropdown<CompanyRelationshipChoice>(
      label: 'Relationship Type',
      icon: Icons.category_outlined,
      isRequired: true,
      defaultValue: 'Select Relationship Type',
      items: items,
      displayText: (t) => t.label,
      idOf: (t) => t.value,
      selectedId: _type,
      searchController: _typeSearch,
      filterLocally: true,
      onChanged: (value) {
        setState(() => _type = value as String?);
        _typeSearch.clear();
      },
    );
  }
}
