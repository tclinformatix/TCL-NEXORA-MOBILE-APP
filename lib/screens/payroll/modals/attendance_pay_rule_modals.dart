import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/payroll/attendance_pay_rule_models.dart';
import '../../../models/payroll/payroll_settings_models.dart';
import '../../../providers/payrollProviders/attendance_pay_rule_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/searchable_dropdown.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/payroll_settings_utils.dart';

/// A note on a form or sheet: a tinted box with an icon.
class AttendancePayRuleNote extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Widget child;

  const AttendancePayRuleNote({
    super.key,
    required this.icon,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(icon, size: 18, color: color),
          Expanded(child: child),
        ],
      ),
    );
  }
}

// ── Info sheet ──────────────────────────────────────────────────────────────

/// What the Attendance Pay Rules screen is about, opened from the app bar's
/// info button (the web prints it as a banner above the table).
class AttendancePayRulesInfoSheet extends StatelessWidget {
  const AttendancePayRulesInfoSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const precedence = [
      ('Location + department', 'the narrowest rule'),
      ('Department', 'beats location'),
      ('Location', 'beats company-wide'),
      ('Company-wide', 'the fallback'),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.info_outline_rounded,
              title: 'About Attendance Pay Rules',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'These rules decide what a day of each attendance status is '
                    'worth. A rule is matched against the pay period\'s start '
                    'date, so a closed period always recalculates with the rule '
                    'it was originally paid under.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Where several rules could apply, the narrowest wins — '
                    'decided separately for each status:',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  for (final (index, step) in precedence.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24 * MediaQuery.textScalerOf(context).scale(0.9),
                            height: 24 * MediaQuery.textScalerOf(context).scale(0.9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.primaryColor.withAlpha(40),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: step.$1,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' — ${step.$2}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Per occurrence: the employee keeps a percentage of the '
                    'daily wage for each such day.\n'
                    'Threshold: one penalty for every N days of the status.',
                    style: theme.textTheme.labelLarge,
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

// ── Details sheet ───────────────────────────────────────────────────────────

/// A rule, read-only: the list row carries everything (there is no details
/// endpoint).
class AttendancePayRuleDetailsModal extends StatelessWidget {
  final AttendancePayRuleModel rule;

  const AttendancePayRuleDetailsModal({super.key, required this.rule});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = attendancePayRuleStatusColor(rule.status);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.event_available_rounded,
              title: 'Attendance Pay Rule',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  InfoRow(
                    icon: Icons.event_available_rounded,
                    iconColor: statusColor,
                    label: 'Attendance Status',
                    valueWidget: GenericChip(
                      label: rule.statusLabel,
                      color: statusColor,
                    ),
                  ),
                  InfoRow(
                    icon: Icons.toggle_on_outlined,
                    iconColor: attendancePayRuleActiveColor(rule.isActive),
                    label: 'Status',
                    valueWidget: SolidColorChip(
                      label: attendancePayRuleActiveLabel(rule.isActive),
                      color: attendancePayRuleActiveColor(rule.isActive),
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                  ),
                  InfoRow(
                    icon: Icons.account_tree_outlined,
                    label: 'Applies To',
                    value: rule.scopeLabel,
                  ),
                  InfoRow(
                    icon: Icons.rule_rounded,
                    label: 'Rule Type',
                    value: rule.modeDisplay.isEmpty
                        ? rule.mode
                        : rule.modeDisplay,
                  ),
                  if (rule.isThreshold) ...[
                    InfoRow(
                      icon: Icons.calendar_view_day_rounded,
                      label: 'Every',
                      value: formatPayrollDays(
                        rule.occurrenceThreshold.toDouble(),
                      ),
                    ),
                    InfoRow(
                      icon: Icons.gavel_rounded,
                      iconColor: AppTheme.dangerColor,
                      label: 'Penalty',
                      valueWidget: Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${formatPayrollDays(rule.penaltyDays)} × '
                            '${formatPayrollPercent(rule.penaltyPercentage)}',
                            textAlign: TextAlign.end,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.dangerColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else
                    InfoRow(
                      icon: Icons.percent_rounded,
                      label: 'Paid',
                      value: formatPayrollPercent(rule.payPercentage),
                    ),
                  InfoRow(
                    icon: Icons.play_circle_outline_rounded,
                    label: 'Effective From',
                    value: formatPayrollDate(rule.effectiveFrom),
                  ),
                  InfoRow(
                    icon: Icons.stop_circle_outlined,
                    label: 'Effective To',
                    value: rule.effectiveTo == null
                        ? 'Open-ended'
                        : formatPayrollDate(rule.effectiveTo),
                  ),
                  InfoRow(
                    icon: Icons.apartment_rounded,
                    label: 'Company',
                    value: rule.companyName,
                  ),
                  InfoRow(
                    icon: Icons.history_toggle_off_rounded,
                    label: 'Created',
                    value: formatPayrollDateTime(rule.createdAt),
                  ),
                  InfoRow(
                    icon: Icons.update_rounded,
                    label: 'Last Updated',
                    value: formatPayrollDateTime(rule.updatedAt),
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

// ── Create / edit form ──────────────────────────────────────────────────────

/// Create / edit form for one rule. Pops the request body; the caller hands it
/// to the provider. Both modes' numbers are always sent: the backend keeps a
/// value for each, and switching a rule's mode later must not read back a
/// blank from the mode it was not using at the time.
class AttendancePayRuleFormModal extends StatefulWidget {
  final int companyId;
  final String companyName;
  final Map<String, String> statusChoices;
  final Map<String, String> modeChoices;
  final AttendancePayRuleModel? initial;

  const AttendancePayRuleFormModal({
    super.key,
    required this.companyId,
    required this.companyName,
    required this.statusChoices,
    required this.modeChoices,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<AttendancePayRuleFormModal> createState() =>
      _AttendancePayRuleFormModalState();
}

class _AttendancePayRuleFormModalState
    extends State<AttendancePayRuleFormModal> {
  static const Map<String, String> _fallbackModes = {
    attendancePayRuleModePerOccurrence: 'Per Occurrence',
    attendancePayRuleModeThreshold: 'Threshold',
  };

  final _statusSearch = TextEditingController();
  final _modeSearch = TextEditingController();
  final _locationSearch = TextEditingController();
  final _departmentSearch = TextEditingController();

  late final TextEditingController _payPercentController;
  late final TextEditingController _thresholdController;
  late final TextEditingController _penaltyDaysController;
  late final TextEditingController _penaltyPercentController;
  late final TextEditingController _fromController;
  late final TextEditingController _toController;

  Timer? _locationDebounce;
  Timer? _departmentDebounce;

  String _status = '';
  String _mode = attendancePayRuleModePerOccurrence;
  int? _locationId;
  int? _departmentId;
  DateTime? _effectiveFrom;
  DateTime? _effectiveTo;
  bool _isActive = true;

  Map<String, String> get _modes =>
      widget.modeChoices.isEmpty ? _fallbackModes : widget.modeChoices;

  bool get _isThreshold => _mode == attendancePayRuleModeThreshold;

  @override
  void initState() {
    super.initState();
    final rule = widget.initial;

    _payPercentController = TextEditingController(
      text: (rule?.payPercentage ?? 100).toStringAsFixed(2),
    );
    _thresholdController = TextEditingController(
      text: (rule?.occurrenceThreshold ?? 1).toString(),
    );
    _penaltyDaysController = TextEditingController(
      text: (rule?.penaltyDays ?? 1).toStringAsFixed(2),
    );
    _penaltyPercentController = TextEditingController(
      text: (rule?.penaltyPercentage ?? 100).toStringAsFixed(2),
    );

    if (rule != null) {
      _status = rule.status;
      _mode = rule.mode;
      _locationId = rule.location;
      _departmentId = rule.department;
      _effectiveFrom = rule.effectiveFrom;
      _effectiveTo = rule.effectiveTo;
      _isActive = rule.isActive;
    }
    _fromController = TextEditingController(
      text: _effectiveFrom == null ? '' : formatPayrollDate(_effectiveFrom),
    );
    _toController = TextEditingController(
      text: _effectiveTo == null ? '' : formatPayrollDate(_effectiveTo),
    );

    _payPercentController.addListener(_refresh);
    _thresholdController.addListener(_refresh);
    _penaltyDaysController.addListener(_refresh);
    _penaltyPercentController.addListener(_refresh);

    _locationSearch.addListener(_onLocationSearchChanged);
    _departmentSearch.addListener(_onDepartmentSearchChanged);

    // Start the pickers from page one of the company, not from whatever search
    // the filter drawer last left in them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AttendancePayRuleProvider>().loadScopeOptions();
    });
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _departmentDebounce?.cancel();
    _statusSearch.dispose();
    _modeSearch.dispose();
    _locationSearch.dispose();
    _departmentSearch.dispose();
    _payPercentController.dispose();
    _thresholdController.dispose();
    _penaltyDaysController.dispose();
    _penaltyPercentController.dispose();
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  // The search boxes have no change hook of their own, so the controller is
  // listened to and the (server-side) search debounced. A search the user did
  // not type — clearing after a pick — is a no-op the provider ignores.
  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<AttendancePayRuleProvider>().searchLocations(
        _locationSearch.text,
      );
    });
  }

  void _onDepartmentSearchChanged() {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<AttendancePayRuleProvider>().searchDepartments(
        _departmentSearch.text,
      );
    });
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  double get _payPercent => double.tryParse(_payPercentController.text) ?? 0;
  int get _threshold => int.tryParse(_thresholdController.text) ?? 0;
  double get _penaltyDays => double.tryParse(_penaltyDaysController.text) ?? 0;
  double get _penaltyPercent =>
      double.tryParse(_penaltyPercentController.text) ?? 0;

  /// An "unrecorded" day is a working day with no attendance record at all, so
  /// pricing it below full pay deducts every working day the sync has not
  /// covered — up to a whole month. Worth saying before it reaches a payslip.
  bool get _unrecordedDeducts {
    if (_status != attendancePayRuleStatusUnrecorded) return false;
    return _isThreshold ? _penaltyPercent > 0 : _payPercent < 100;
  }

  bool get _mirrorsSettings =>
      _status == attendancePayRuleStatusLate &&
      _locationId == null &&
      _departmentId == null;

  void _submit() {
    if (_status.isEmpty) {
      _warn('Please select an attendance status');
      return;
    }
    final from = _effectiveFrom;
    if (from == null) {
      _warn('Please select the effective from date');
      return;
    }
    final to = _effectiveTo;
    if (to != null && from.isAfter(to)) {
      _warn('Effective from must be on or before effective to');
      return;
    }

    if (_isThreshold) {
      if (_threshold < 1) {
        _warn('Threshold must be at least 1 day');
        return;
      }
      if (_penaltyDaysController.text.trim().isEmpty || _penaltyDays < 0) {
        _warn('Penalty days cannot be negative');
        return;
      }
      if (_penaltyPercent < 0 || _penaltyPercent > 100) {
        _warn('Penalty percentage must be between 0 and 100');
        return;
      }
    } else if (_payPercentController.text.trim().isEmpty ||
        _payPercent < 0 ||
        _payPercent > 100) {
      _warn('Paid percentage must be between 0 and 100');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'company': widget.companyId,
      'location': _locationId,
      'department': _departmentId,
      'status': _status,
      'mode': _mode,
      'pay_percentage': _payPercent.toStringAsFixed(2),
      'occurrence_threshold': _threshold < 1 ? 1 : _threshold,
      'penalty_days': _penaltyDays.toStringAsFixed(2),
      'penalty_percentage': _penaltyPercent.toStringAsFixed(2),
      'effective_from': payrollSettingsDateParam(from),
      'effective_to': to == null ? null : payrollSettingsDateParam(to),
      'is_active': _isActive,
    });
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final current = (isFrom ? _effectiveFrom : _effectiveTo) ?? DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _effectiveFrom = picked;
        _fromController.text = formatPayrollDate(picked);
      } else {
        _effectiveTo = picked;
        _toController.text = formatPayrollDate(picked);
      }
    });
  }

  Widget _fieldRow(List<Widget> fields) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, field) in fields.indexed) ...[
                if (index > 0) const SizedBox(width: 16),
                Expanded(child: field),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (final (index, field) in fields.indexed) ...[
              if (index > 0) const SizedBox(height: 16),
              field,
            ],
          ],
        );
      },
    );
  }

  Widget _choiceDropdown({
    required String label,
    required Map<String, String> choices,
    required String selectedKey,
    required TextEditingController searchController,
    required ValueChanged<String> onChanged,
  }) {
    return SearchableDropdown(
      isDense: false,
      isRequired: true,
      label: label,
      defaultValue: 'Select ${label.toLowerCase()}',
      selectedValue: selectedKey.isEmpty
          ? null
          : (choices[selectedKey] ?? selectedKey),
      values: choices.values.toList(growable: false),
      searchController: searchController,
      filterLocally: true,
      onChanged: (value) {
        if (value == null) return;
        for (final entry in choices.entries) {
          if (entry.value == value) {
            setState(() => onChanged(entry.key));
            break;
          }
        }
        searchController.clear();
      },
    );
  }

  Widget _decimalField({
    required String label,
    required String hint,
    required TextEditingController controller,
    String? help,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextFormField(
          isRequired: true,
          label: label,
          hint: hint,
          controller: controller,
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [InputFormatting.toDecimalPlaces()],
        ),
        if (help != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(help, style: Theme.of(context).textTheme.labelLarge),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendancePayRuleProvider>();
    final theme = Theme.of(context);
    final rule = widget.initial;

    // The rule's own location / department may not be among the 20 the picker
    // holds (or may have been pushed out by a search): keep them resolvable.
    final locationItems = [...provider.locationOptions.items];
    if (_locationId != null &&
        !locationItems.any((o) => o.id == _locationId) &&
        rule?.location == _locationId &&
        rule?.locationName != null) {
      locationItems.insert(
        0,
        AttendancePayRuleScopeOption(
          id: _locationId!,
          label: rule!.locationName!,
        ),
      );
    }
    final departmentItems = [...provider.departmentOptions.items];
    if (_departmentId != null &&
        !departmentItems.any((o) => o.id == _departmentId) &&
        rule?.department == _departmentId &&
        rule?.departmentName != null) {
      departmentItems.insert(
        0,
        AttendancePayRuleScopeOption(
          id: _departmentId!,
          label: rule!.departmentName!,
        ),
      );
    }

    final reading = attendancePayRuleReading(
      statusLabel: _status.isEmpty
          ? null
          : (widget.statusChoices[_status] ?? rule?.statusDisplay ?? _status),
      isThreshold: _isThreshold,
      payPercentage: _payPercent,
      threshold: _threshold,
      penaltyDays: _penaltyDays,
      penaltyPercentage: _penaltyPercent,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  ModalHeaderSliverAppBar(
                    icon: widget.isEdit
                        ? Icons.edit_note_rounded
                        : Icons.add_circle_outline_rounded,
                    title: widget.isEdit
                        ? 'Edit Attendance Pay Rule'
                        : 'Create Attendance Pay Rule',
                    onClose: () => Navigator.pop(context),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    sliver: SliverList.list(
                      children: [
                        SearchableDropdown(
                          isDense: false,
                          isRequired: true,
                          enabled: false,
                          label: 'Company',
                          defaultValue: widget.companyName,
                          selectedValue: widget.companyName,
                          values: [widget.companyName],
                          onChanged: (_) {},
                        ),
                        const SizedBox(height: 16),

                        _fieldRow([
                          _choiceDropdown(
                            label: 'Attendance Status',
                            choices: widget.statusChoices,
                            selectedKey: _status,
                            searchController: _statusSearch,
                            onChanged: (key) => _status = key,
                          ),
                          _choiceDropdown(
                            label: 'Rule Type',
                            choices: _modes,
                            selectedKey: _mode,
                            searchController: _modeSearch,
                            onChanged: (key) => _mode = key,
                          ),
                        ]),
                        const SizedBox(height: 16),

                        _fieldRow([
                          EntityFilterDropdown<AttendancePayRuleScopeOption>(
                            label: 'Location',
                            icon: Icons.location_on_outlined,
                            defaultValue: 'All locations',
                            items: locationItems,
                            displayText: (o) => o.label,
                            idOf: (o) => o.id,
                            selectedId: _locationId,
                            searchController: _locationSearch,
                            hasMore: provider.locationOptions.hasMore,
                            isLoadingMore:
                                provider.locationOptions.isLoadingMore,
                            onLoadMore: provider.loadMoreLocations,
                            onChanged: (id) {
                              setState(() => _locationId = id as int?);
                              _locationSearch.clear();
                            },
                          ),
                          EntityFilterDropdown<AttendancePayRuleScopeOption>(
                            label: 'Department',
                            icon: Icons.groups_2_outlined,
                            defaultValue: 'All departments',
                            items: departmentItems,
                            displayText: (o) => o.label,
                            idOf: (o) => o.id,
                            selectedId: _departmentId,
                            searchController: _departmentSearch,
                            hasMore: provider.departmentOptions.hasMore,
                            isLoadingMore:
                                provider.departmentOptions.isLoadingMore,
                            onLoadMore: provider.loadMoreDepartments,
                            onChanged: (id) {
                              setState(() => _departmentId = id as int?);
                              _departmentSearch.clear();
                            },
                          ),
                        ]),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Leave a scope on "All" to apply to every location '
                            'or department.',
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (!_isThreshold)
                          _decimalField(
                            label: 'Paid Percentage (%)',
                            hint: 'e.g. 50',
                            controller: _payPercentController,
                            help:
                                'How much of the daily wage the employee still '
                                'earns. 100 costs nothing; 0 deducts the '
                                'whole day.',
                          )
                        else ...[
                          _fieldRow([
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CustomTextFormField(
                                  isRequired: true,
                                  label: 'Every N Days',
                                  hint: 'e.g. 2',
                                  controller: _thresholdController,
                                  textInputType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Penalise once for every this many days.',
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                              ],
                            ),
                            _decimalField(
                              label: 'Penalty Days',
                              hint: 'e.g. 1',
                              controller: _penaltyDaysController,
                              help: 'Days of wage one penalty is worth.',
                            ),
                            _decimalField(
                              label: 'Penalty Percentage (%)',
                              hint: 'e.g. 50',
                              controller: _penaltyPercentController,
                              help: 'How much of those days is deducted.',
                            ),
                          ]),
                        ],
                        const SizedBox(height: 16),

                        _fieldRow([
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CustomTextFormField(
                                isRequired: true,
                                label: 'Effective From',
                                hint: 'Select date',
                                controller: _fromController,
                                isReadOnly: true,
                                suffixIcon: const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 18,
                                ),
                                onTap: () => _pickDate(isFrom: true),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Matched against the pay period\'s start '
                                  'date, so closed periods keep the rule they '
                                  'were calculated with.',
                                  style: theme.textTheme.labelLarge,
                                ),
                              ),
                            ],
                          ),
                          CustomTextFormField(
                            label: 'Effective To',
                            hint: 'Open-ended',
                            controller: _toController,
                            isReadOnly: true,
                            suffixIcon: _effectiveTo == null
                                ? const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 18,
                                  )
                                : IconButton(
                                    tooltip: 'Clear (open-ended)',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => setState(() {
                                      _effectiveTo = null;
                                      _toController.clear();
                                    }),
                                  ),
                            onTap: () => _pickDate(isFrom: false),
                          ),
                        ]),
                        const SizedBox(height: 8),

                        SwitchListTile.adaptive(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _isActive,
                          onChanged: (v) => setState(() => _isActive = v),
                          title: const Text('Is Active'),
                        ),

                        if (reading != null) ...[
                          const SizedBox(height: 8),
                          AttendancePayRuleNote(
                            icon: Icons.calculate_outlined,
                            color: AppTheme.primaryColor,
                            child: Text(
                              reading,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                        if (_mirrorsSettings) ...[
                          const SizedBox(height: 8),
                          AttendancePayRuleNote(
                            icon: Icons.sync_alt_rounded,
                            color: Colors.blueGrey,
                            child: Text(
                              'The company-wide Late rule is kept in step with '
                              'the Late Penalty in Payroll Settings, in both '
                              'directions.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                        if (_unrecordedDeducts) ...[
                          const SizedBox(height: 8),
                          AttendancePayRuleNote(
                            icon: Icons.warning_amber_rounded,
                            color: Colors.orange,
                            child: Text(
                              'Unrecorded days have no attendance record at '
                              'all — they are not days somebody was marked '
                              'absent. Below full pay, every working day the '
                              'attendance sync has not covered is deducted, so '
                              'a pay period with no attendance imported yet can '
                              'deduct a whole month\'s salary.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _submit,
                  icon: Icon(
                    widget.isEdit
                        ? Icons.check_circle_outline_rounded
                        : Icons.save_rounded,
                  ),
                  label: Text(widget.isEdit ? 'Update Rule' : 'Create Rule'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
