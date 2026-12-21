import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/employee_id_settings_models.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/employee_id_settings_utils.dart';
import '../utils/employee_id_tools_widgets.dart';

/// Create and edit form for a company's employee ID settings. It validates
/// locally and pops an [EmployeeIdSettingsFormData]; the caller sends it
/// (`createSettings` / `updateSettings`).
///
/// A live sample ID sits under the company and follows every change, worked out
/// the way the server builds one (see [simulateEmployeeId]). The ID format is
/// one of the server's own choices: the column is a choices field, so a free
/// template (which the web's form offers) would be refused with a 400.
///
/// A template names the prefixes it needs, and the API refuses a template whose
/// prefix is switched off, so that combination is shown as a warning and the
/// submit button stays disabled until it is fixed. Picking a format switches the
/// three prefixes to match it, as the web does.
///
/// The hosts hand over the options they loaded. Edit seeds itself from
/// [initial], keeps that record's own company, format, padding and case
/// selectable even when the options lack them (they failed to load), and shows
/// the company read-only (a company has one record).
class EmployeeIdSettingsFormModal extends StatefulWidget {
  final EmployeeIdSettingsDetailModel? initial;
  final List<EmployeeIdCompany> companies;
  final List<EmployeeIdChoice> idFormats;
  final List<EmployeeIdChoice> paddingTypes;
  final List<EmployeeIdChoice> caseFormats;

  /// The company new settings start in (the list's selected one).
  final int? preselectedCompanyId;

  const EmployeeIdSettingsFormModal({
    super.key,
    this.initial,
    this.companies = const [],
    this.idFormats = const [],
    this.paddingTypes = const [],
    this.caseFormats = const [],
    this.preselectedCompanyId,
  });

  bool get isEdit => initial != null;

  @override
  State<EmployeeIdSettingsFormModal> createState() =>
      _EmployeeIdSettingsFormModalState();
}

class _EmployeeIdSettingsFormModalState
    extends State<EmployeeIdSettingsFormModal> {
  // `EmployeeIDCreationSettings` limits (business_company/models.py).
  static const int _lengthMin = 1;
  static const int _lengthMax = 10;
  static const int _separatorMax = 5;

  // The model's own defaults.
  static const String _defaultFormat =
      '{company_prefix}{location_prefix}{id_number}';
  static const String _defaultPadding = '0';
  static const String _defaultCase = 'upper';

  final _length = TextEditingController(text: '4');
  final _start = TextEditingController(text: '1');
  final _separator = TextEditingController();

  // Each searchable dropdown gets its own controller, owned by this State (see
  // `EntityFilterDropdown`): the pick is remembered against it.
  final _companySearch = TextEditingController();
  final _formatSearch = TextEditingController();

  int? _companyId;
  String? _idFormat;
  String? _paddingType;
  String? _caseFormat;
  bool _useCompany = true;
  bool _useLocation = true;
  bool _useDepartment = false;
  bool _analyzeExisting = true;
  bool _allowDuplicates = false;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    final settings = widget.initial;
    if (settings != null) {
      _length.text = settings.idLength.toString();
      _start.text = settings.startingNumber.toString();
      _separator.text = settings.separator;
      _companyId = settings.companyId == 0 ? null : settings.companyId;
      _idFormat = settings.idFormat.isEmpty ? null : settings.idFormat;
      _paddingType = settings.paddingType;
      _caseFormat = settings.caseFormat;
      _useCompany = settings.useCompanyPrefix;
      _useLocation = settings.useLocationPrefix;
      _useDepartment = settings.useDepartmentPrefix;
      _analyzeExisting = settings.analyzeExistingIds;
      _allowDuplicates = settings.allowDuplicates;
      _isActive = settings.isActive;
    } else {
      final preselected = widget.preselectedCompanyId;
      _companyId =
          preselected ??
          (widget.companies.isEmpty ? null : widget.companies.first.id);
      _idFormat = _pick(widget.idFormats, _defaultFormat);
      _paddingType = _pick(widget.paddingTypes, _defaultPadding);
      _caseFormat = _pick(widget.caseFormats, _defaultCase);
      _syncPrefixesToFormat();
    }
  }

  /// [preferred] when the choices have it, else the first choice.
  static String? _pick(List<EmployeeIdChoice> choices, String preferred) =>
      choices.any((c) => c.value == preferred)
      ? preferred
      : choices.firstOrNull?.value;

  @override
  void dispose() {
    for (final controller in [
      _length,
      _start,
      _separator,
      _companySearch,
      _formatSearch,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Switches the three prefixes to the ones the format names.
  void _syncPrefixesToFormat() {
    final format = _idFormat;
    if (format == null) return;
    _useCompany = format.contains(companyPrefixTag);
    _useLocation = format.contains(locationPrefixTag);
    _useDepartment = format.contains(departmentPrefixTag);
  }

  // ── Derived ───────────────────────────────────────────────────────────────

  int get _lengthValue => int.tryParse(_length.text.trim()) ?? 0;
  int get _startValue => int.tryParse(_start.text.trim()) ?? 0;

  List<String> get _problems => idFormatProblems(
    idFormat: _idFormat ?? '',
    useCompanyPrefix: _useCompany,
    useLocationPrefix: _useLocation,
    useDepartmentPrefix: _useDepartment,
  );

  /// The company's prefix for the sample: the record's own when editing, else
  /// the name's first three letters (what the server falls back to; the utils
  /// list does not carry the company's own ID prefix).
  String get _sampleCompanyPrefix {
    final stored = widget.initial?.companyPrefix ?? '';
    if (stored.isNotEmpty) return stored;
    final name =
        widget.companies.where((c) => c.id == _companyId).firstOrNull?.name ??
        widget.initial?.companyName ??
        '';
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'CMP';
    return trimmed.length <= 3 ? trimmed : trimmed.substring(0, 3);
  }

  String get _sample => simulateEmployeeId(
    idFormat: _idFormat ?? '',
    useCompanyPrefix: _useCompany,
    useLocationPrefix: _useLocation,
    useDepartmentPrefix: _useDepartment,
    idLength: _lengthValue.clamp(_lengthMin, _lengthMax),
    paddingType: _paddingType ?? _defaultPadding,
    startingNumber: _startValue < 1 ? 1 : _startValue,
    caseFormat: _caseFormat ?? _defaultCase,
    separator: _separator.text,
    companyPrefix: _sampleCompanyPrefix,
  );

  // ── Submit ────────────────────────────────────────────────────────────────

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final companyId = _companyId;
    final format = _idFormat;
    final padding = _paddingType;
    final caseFormat = _caseFormat;

    if (companyId == null) {
      _warn('Please select a company');
      return;
    }
    if (format == null || format.isEmpty) {
      _warn('Please select an ID format');
      return;
    }
    if (_lengthValue < _lengthMin || _lengthValue > _lengthMax) {
      _warn('Numeric length must be between $_lengthMin and $_lengthMax');
      return;
    }
    if (_startValue < 1) {
      _warn('Starting number must be at least 1');
      return;
    }
    if (padding == null) {
      _warn('Please select a padding style');
      return;
    }
    if (caseFormat == null) {
      _warn('Please select a prefix case');
      return;
    }
    if (_problems.isNotEmpty) {
      _warn(_problems.first);
      return;
    }

    Navigator.pop(
      context,
      EmployeeIdSettingsFormData(
        companyId: companyId,
        useCompanyPrefix: _useCompany,
        useLocationPrefix: _useLocation,
        useDepartmentPrefix: _useDepartment,
        idFormat: format,
        idLength: _lengthValue,
        paddingType: padding,
        startingNumber: _startValue,
        separator: _separator.text.trim(),
        caseFormat: caseFormat,
        analyzeExistingIds: _analyzeExisting,
        allowDuplicates: _allowDuplicates,
        isActive: _isActive,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  static const Widget _gap = SizedBox(height: 16);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final problems = _problems;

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
                  : Icons.badge_outlined,
              title: widget.isEdit
                  ? 'Edit Employee ID Settings'
                  : 'Create Employee ID Settings',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              // One box (not a lazy list), so every field is built at once.
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _companyField(),
                    _gap,
                    EmployeeIdBanner(
                      caption: 'Live sample ID',
                      employeeId: _sample,
                      color: Colors.blue,
                      icon: Icons.auto_fix_high_rounded,
                      showCopy: false,
                      note:
                          'Uses "LOC" and "DEP" for the location and '
                          'department prefix.',
                    ),
                    _gap,
                    _formatField(),
                    if ((_idFormat ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 2),
                        child: Text(
                          _idFormat!,
                          key: const ValueKey('employee-id-template'),
                          style: employeeIdTextStyle(
                            context,
                            base: theme.textTheme.labelLarge,
                          ),
                        ),
                      ),
                    if (problems.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _problemsCard(problems),
                    ],
                    _gap,
                    _prefixSwitches(),
                    _gap,
                    // Numeric length and starting number side by side, the
                    // padding style on its own, then separator and case.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: CustomTextFormField(
                            isRequired: true,
                            controller: _length,
                            label: 'Numeric Length',
                            hint: '$_lengthMin - $_lengthMax',
                            textInputType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(2),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        Expanded(
                          child: CustomTextFormField(
                            isRequired: true,
                            controller: _start,
                            label: 'Starting Number',
                            hint: 'At least 1',
                            textInputType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(9),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    _gap,
                    _paddingField(),
                    _gap,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: CustomTextFormField(
                            controller: _separator,
                            label: 'Separator',
                            hint: 'e.g. - or _',
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(_separatorMax),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        Expanded(child: _caseField()),
                      ],
                    ),
                    _gap,
                    _switch(
                      key: 'employee-id-analyze-existing',
                      title: 'Analyze Existing IDs',
                      subtitle:
                          'Continue each prefix from the highest number '
                          'already used.',
                      value: _analyzeExisting,
                      onChanged: (v) => setState(() => _analyzeExisting = v),
                    ),
                    _switch(
                      key: 'employee-id-allow-duplicates',
                      title: 'Allow Duplicate IDs',
                      subtitle: 'Not recommended.',
                      value: _allowDuplicates,
                      onChanged: (v) => setState(() => _allowDuplicates = v),
                    ),
                    _switch(
                      key: 'employee-id-is-active',
                      title: 'Active',
                      subtitle: 'Whether these settings are in use.',
                      value: _isActive,
                      onChanged: (v) => setState(() => _isActive = v),
                    ),
                    _gap,
                    ElevatedButton.icon(
                      key: const ValueKey('employee-id-submit'),
                      onPressed: problems.isEmpty ? _submit : null,
                      icon: Icon(
                        widget.isEdit
                            ? Icons.check_circle_outline_rounded
                            : Icons.save_rounded,
                      ),
                      label: Text(
                        widget.isEdit ? 'Update Settings' : 'Create Settings',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _problemsCard(List<String> problems) {
    return Container(
      key: const ValueKey('employee-id-problems'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: Colors.orange.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: Colors.orange.withAlpha(120)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Colors.orange,
            size: 20,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                for (final problem in problems)
                  Text(problem, style: Theme.of(context).textTheme.labelLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _switch({
    required String key,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      dense: true,
      key: ValueKey(key),
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.labelLarge),
    );
  }

  Widget _prefixSwitches() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Prefix Segments',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        _switch(
          key: 'employee-id-use-company',
          title: 'Use Company Prefix',
          subtitle: 'Start the ID with the company prefix.',
          value: _useCompany,
          onChanged: (v) => setState(() => _useCompany = v),
        ),
        _switch(
          key: 'employee-id-use-location',
          title: 'Use Location Prefix',
          subtitle: "Add the employee's location prefix.",
          value: _useLocation,
          onChanged: (v) => setState(() => _useLocation = v),
        ),
        _switch(
          key: 'employee-id-use-department',
          title: 'Use Department Prefix',
          subtitle: "Add the employee's department prefix.",
          value: _useDepartment,
          onChanged: (v) => setState(() => _useDepartment = v),
        ),
      ],
    );
  }

  // ── Pickers ───────────────────────────────────────────────────────────────

  /// [stored] first when the choices lack it, so the record's own value stays
  /// selectable.
  List<EmployeeIdChoice> _withStored(
    List<EmployeeIdChoice> choices,
    String? stored,
    String storedLabel,
  ) {
    if (stored == null ||
        stored.isEmpty ||
        choices.any((c) => c.value == stored)) {
      return choices;
    }
    return [EmployeeIdChoice(stored, storedLabel), ...choices];
  }

  Widget _companyField() {
    final initial = widget.initial;
    final stored = _companyId;
    // The record's own company stays listed even when the options lack it.
    final items =
        stored != null &&
            initial != null &&
            !widget.companies.any((c) => c.id == stored)
        ? [
            EmployeeIdCompany(
              id: stored,
              name: initial.companyName.isEmpty
                  ? 'Company #$stored'
                  : initial.companyName,
            ),
            ...widget.companies,
          ]
        : widget.companies;

    return CompanyFilterDropdown<EmployeeIdCompany>(
      isRequired: true,
      // A company has one set of ID settings, so an existing record keeps its
      // company.
      enabled: !widget.isEdit,
      items: items,
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: _companyId,
      searchController: _companySearch,
      filterLocally: true,
      onChanged: (value) {
        // A company is required, so clearing it keeps the current one.
        if (value != null) setState(() => _companyId = value as int);
        _companySearch.clear();
      },
    );
  }

  Widget _formatField() {
    final initial = widget.initial;
    final items = _withStored(
      widget.idFormats,
      _idFormat,
      initial?.formatLabel.isNotEmpty == true
          ? initial!.formatLabel
          : (_idFormat ?? ''),
    );

    return EntityFilterDropdown<EmployeeIdChoice>(
      label: 'ID Format',
      icon: Icons.pin_outlined,
      isRequired: true,
      defaultValue: 'Select ID Format',
      items: items,
      displayText: (f) => f.label,
      idOf: (f) => f.value,
      selectedId: _idFormat,
      searchController: _formatSearch,
      filterLocally: true,
      onChanged: (value) {
        // A format is required, so clearing it keeps the current one.
        if (value != null) {
          setState(() {
            _idFormat = value as String;
            _syncPrefixesToFormat();
          });
        }
        _formatSearch.clear();
      },
    );
  }

  Widget _paddingField() {
    final initial = widget.initial;
    return EntityFilterDropdown<EmployeeIdChoice>(
      label: 'Padding Style',
      icon: Icons.format_list_numbered_rounded,
      defaultValue: 'Select Padding',
      items: _withStored(
        widget.paddingTypes,
        _paddingType,
        initial?.paddingLabel ?? (_paddingType ?? ''),
      ),
      displayText: (p) => p.label,
      idOf: (p) => p.value,
      selectedId: _paddingType,
      onChanged: (value) {
        if (value != null) setState(() => _paddingType = value as String);
      },
    );
  }

  Widget _caseField() {
    final initial = widget.initial;
    return EntityFilterDropdown<EmployeeIdChoice>(
      label: 'Prefix Case',
      icon: Icons.text_fields_rounded,
      defaultValue: 'Select Case',
      items: _withStored(
        widget.caseFormats,
        _caseFormat,
        initial?.caseLabel ?? (_caseFormat ?? ''),
      ),
      displayText: (c) => c.label,
      idOf: (c) => c.value,
      selectedId: _caseFormat,
      onChanged: (value) {
        if (value != null) setState(() => _caseFormat = value as String);
      },
    );
  }
}
