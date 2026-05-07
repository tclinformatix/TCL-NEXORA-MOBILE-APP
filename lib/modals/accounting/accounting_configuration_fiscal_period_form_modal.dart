import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/bullet_list.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/accounting/configuration/accounting_config_fiscal_models.dart';
import '../../theme/app_theme.dart';

enum AccountingConfigurationFiscalPeriodFormMode { create, edit, view }

class AccountingConfigurationFiscalPeriodFormModal extends StatefulWidget {
  final AccountingConfigurationFiscalPeriodFormMode mode;
  final String companyUuid;
  final FiscalPeriodModel? initialFiscalPeriod;

  const AccountingConfigurationFiscalPeriodFormModal({
    super.key,
    required this.mode,
    required this.companyUuid,
    this.initialFiscalPeriod,
  });

  @override
  State<AccountingConfigurationFiscalPeriodFormModal> createState() => _AccountingConfigurationFiscalPeriodFormModalState();
}

class _AccountingConfigurationFiscalPeriodFormModalState extends State<AccountingConfigurationFiscalPeriodFormModal> {
  String? _selectedFiscalYearUuid;
  FiscalYearModel? _selectedFiscalYear;

  final TextEditingController _nameController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();

  FiscalPeriodStatus _status = FiscalPeriodStatus.open;

  String? _fiscalYearError;
  String? _nameError;
  String? _startDateError;
  String? _endDateError;
  String? _statusError;
  String? _uniqueNameError;

  bool get _isView => widget.mode == AccountingConfigurationFiscalPeriodFormMode.view;

  @override
  void initState() {
    super.initState();

    final initial = widget.initialFiscalPeriod;
    _selectedFiscalYearUuid = initial?.fiscalYearId;
    _nameController.text = initial?.name ?? '';
    _startDate = initial?.startDate;
    _endDate = initial?.endDate;
    _startDateController.text = _formatDate(_startDate);
    _endDateController.text = _formatDate(_endDate);
    _status = initial?.status ?? FiscalPeriodStatus.open;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncSelectedFiscalYearFromProvider();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  void _syncSelectedFiscalYearFromProvider() {
    final fiscalYears = context.read<AccountingConfigurationProvider>().fiscalYearsByCompany;
    final uuid = _selectedFiscalYearUuid;
    if (uuid == null) return;

    try {
      final fy = fiscalYears.firstWhere((e) => e.id == uuid);
      setState(() {
        _selectedFiscalYear = fy;
      });
    } catch (_) {
      // ignore
    }
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    return DateFormat('dd-MM-yyyy').format(d);
  }

  String _formatFiscalYearLabel(FiscalYearModel fy) {
    return '${DateFormat('dd-MM-yyyy').format(fy.startDate)} to ${DateFormat('dd-MM-yyyy').format(fy.endDate)}${fy.isActive ? ' (Active)' : ''}';
  }

  int? _durationDays() {
    if (_startDate == null || _endDate == null) return null;
    return _endDate!.difference(_startDate!).inDays + 1;
  }

  List<String> _statusOptions() {
    return const ['Open', 'Closed', 'Locked'];
  }

  FiscalPeriodStatus? _statusFromLabel(String? value) {
    return switch (value) {
      'Open' => FiscalPeriodStatus.open,
      'Closed' => FiscalPeriodStatus.closed,
      'Locked' => FiscalPeriodStatus.locked,
      _ => null,
    };
  }

  String _statusToLabel(FiscalPeriodStatus status) {
    return switch (status) {
      FiscalPeriodStatus.open => 'Open',
      FiscalPeriodStatus.closed => 'Closed',
      FiscalPeriodStatus.locked => 'Locked',
    };
  }

  Future<void> setApiErrorsFromMessage(String? message) async {
    if (message == null) return;

    log(message, name: 'AccountingConfigurationFiscalPeriodFormModal.setApiErrorsFromMessage');


    const fiscalYearKey = 'fiscal_year:';
    const startKey = 'start_date:';
    const endKey = 'end_date:';
    const nameKey = 'name:';
    const statusKey = 'status:';
    const uniqueNameKeys = ['name', 'unique'];

    String? fiscalYearErr;
    String? startErr;
    String? endErr;
    String? nameErr;
    String? statusErr;
    String? uniqueNameErr;

    if (message.contains(fiscalYearKey)) {
      final after = message.split(fiscalYearKey)[1];
      fiscalYearErr = after.split('|').first.trim();
    }
    if (message.contains(startKey)) {
      final after = message.split(startKey)[1];
      startErr = after.split('|').first.trim();
    }
    if (message.contains(endKey)) {
      final after = message.split(endKey)[1];
      endErr = after.split('|').first.trim();
    }
    if (message.contains(nameKey)) {
      final after = message.split(nameKey)[1];
      nameErr = after.split('|').first.trim();
    }
    if (message.contains(statusKey)) {
      final after = message.split(statusKey)[1];
      statusErr = after.split('|').first.trim();
    }
    if (uniqueNameKeys.any((k) => message.contains(k))) {
      uniqueNameErr = 'The Period name must be unique within the fiscal year';
    }

    if (fiscalYearErr == null && startErr == null && endErr == null && nameErr == null && statusErr == null && uniqueNameErr == null && message.isNotEmpty) {
      CustomToast.showToast(message, type: ToastType.error);
      return;
    }

    setState(() {
      _fiscalYearError = fiscalYearErr ?? statusErr;
      _startDateError = startErr;
      _endDateError = endErr;
      _nameError = nameErr;
      _statusError = statusErr;
      _uniqueNameError = uniqueNameErr;
    });
  }

  Future<void> _pickStartDate(DateTime? initialDate, DateTime? lastDate) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? widget.initialFiscalPeriod?.startDate ?? initialDate ?? now,
      firstDate: initialDate ?? DateTime(1990),
      lastDate: lastDate ?? DateTime(2100),
    );

    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = _formatDate(picked);
      _startDateError = null;
      _endDateError = null;
    });
  }

  Future<void> _pickEndDate(DateTime? initialDate, DateTime? lastDate) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? widget.initialFiscalPeriod?.endDate ?? initialDate ?? now,
      firstDate: initialDate ?? DateTime(1990),
      lastDate: lastDate ?? DateTime(2100),
    );

    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = _formatDate(picked);
      _startDateError = null;
      _endDateError = null;
    });
  }

  String? _validateFiscalYear() {
    if (_selectedFiscalYearUuid == null || _selectedFiscalYear == null) return 'This field is required';
    return null;
  }

  String? _validateName() {
    if (_nameController.text.trim().isEmpty) return 'This field is required';
    return null;
  }

  String? _validateStartDate() {
    if (_startDate == null) return 'This field is required';
    final fy = _selectedFiscalYear;
    if (fy != null && _startDate!.isBefore(DateTime(fy.startDate.year, fy.startDate.month, fy.startDate.day))) {
      return 'Start date must be within fiscal year range';
    }
    return null;
  }

  String? _validateEndDate() {
    if (_endDate == null) return 'This field is required';
    if (_startDate != null && _endDate!.isBefore(_startDate!)) {
      return 'End date cannot be before start date';
    }
    final fy = _selectedFiscalYear;
    if (fy != null && _endDate!.isAfter(DateTime(fy.endDate.year, fy.endDate.month, fy.endDate.day))) {
      return 'End date must be within fiscal year range';
    }
    return null;
  }

  bool get _lockedInvariant {
    final initial = widget.initialFiscalPeriod;
    if (initial == null) return false;
    return initial.status == FiscalPeriodStatus.locked;
  }

  Future<void> _submit() async {
    setState(() {
      _fiscalYearError = null;
      _nameError = null;
      _startDateError = null;
      _endDateError = null;
      _statusError = null;
      _uniqueNameError = null;
    });

    if (_lockedInvariant) {
      CustomToast.showToast('Locked periods cannot be modified', type: ToastType.warning);
      return;
    }

    final fyErr = _validateFiscalYear();
    final nameErr = _validateName();
    final startErr = _validateStartDate();
    final endErr = _validateEndDate();

    if (fyErr != null || nameErr != null || startErr != null || endErr != null) {
      setState(() {
        _fiscalYearError = fyErr;
        _nameError = nameErr;
        _startDateError = startErr;
        _endDateError = endErr;
      });
      return;
    }

    log(
      'Fiscal period submit: fy=$_selectedFiscalYearUuid name=${_nameController.text} start=${_startDate?.toIso8601String()} end=${_endDate?.toIso8601String()} status=${_status.name}',
      name: 'AccountingConfigurationFiscalPeriodFormModal.submit',
    );

    final provider = context.read<AccountingConfigurationProvider>();

    try {
      if (widget.mode == AccountingConfigurationFiscalPeriodFormMode.create) {
        await provider.createFiscalPeriod(
          companyUuid: widget.companyUuid,
          fiscalYearUuid: _selectedFiscalYearUuid!,
          startDate: _startDate!,
          endDate: _endDate!,
          name: _nameController.text.trim(),
          status: _status,
        );
        if (!mounted) return;
        Navigator.pop(context);
        return;
      }

      if (widget.mode == AccountingConfigurationFiscalPeriodFormMode.edit) {
        final existing = widget.initialFiscalPeriod;
        if (existing == null) return;

        await provider.updateFiscalPeriod(
          fiscalPeriodUuid: existing.id,
          companyUuid: widget.companyUuid,
          fiscalYearUuid: _selectedFiscalYearUuid!,
          startDate: _startDate!,
          endDate: _endDate!,
          name: _nameController.text.trim(),
          status: _status,
        );

        if (!mounted) return;
        Navigator.pop(context);
        return;
      }
    } on ApiException catch (e) {
      await setApiErrorsFromMessage(e.message);
    } catch (_) {
      // keep modal open
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.mode == AccountingConfigurationFiscalPeriodFormMode.create
        ? 'Add Fiscal Period'
        : widget.mode == AccountingConfigurationFiscalPeriodFormMode.edit
            ? 'Edit Fiscal Period'
            : 'Fiscal Period Details';

    final submitLabel = widget.mode == AccountingConfigurationFiscalPeriodFormMode.create ? 'Create Period' : 'Update Period';

    final fiscalYears = context.watch<AccountingConfigurationProvider>().fiscalYearsByCompany;
    final fiscalYearLabels = fiscalYears.map(_formatFiscalYearLabel).toList();

    final selectedFyLabel = _selectedFiscalYear != null ? _formatFiscalYearLabel(_selectedFiscalYear!) : null;

    final duration = _durationDays();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.mode == AccountingConfigurationFiscalPeriodFormMode.edit ? Icons.edit_outlined : Icons.calendar_today_outlined,
              title: title,
              onClose: () {
                Navigator.pop(context);
              },
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  SearchFilterDropdown(
                    isDense: false,
                    enabled: !_isView && widget.mode == AccountingConfigurationFiscalPeriodFormMode.create,
                    label: 'Fiscal Year',
                    defaultValue: widget.mode == AccountingConfigurationFiscalPeriodFormMode.create
                        ? 'Select fiscal year'
                        : selectedFyLabel ?? '',
                    selectedValue: widget.mode == AccountingConfigurationFiscalPeriodFormMode.create ? selectedFyLabel : null,
                    values: widget.mode == AccountingConfigurationFiscalPeriodFormMode.create ? fiscalYearLabels : const [],
                    onChanged: (value) {
                      if (value == null) return;
                      final idx = fiscalYearLabels.indexOf(value);
                      if (idx < 0 || idx >= fiscalYears.length) return;
                      setState(() {
                        _selectedFiscalYear = fiscalYears[idx];
                        _selectedFiscalYearUuid = fiscalYears[idx].id;
                        _fiscalYearError = null;
                      });
                    },
                  ),
                  if (widget.mode == AccountingConfigurationFiscalPeriodFormMode.edit) ...[
                    Text(
                      'Fiscal year cannot be changed after creation',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                  if (_fiscalYearError != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _fiscalYearError!,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppTheme.dangerColor),
                    ),
                  ],

                  const SizedBox(height: 12),

                  if (_selectedFiscalYear != null) ...[
                    _FiscalYearRangeCard(
                      range: _formatFiscalYearLabel(_selectedFiscalYear!),
                    ),
                    const SizedBox(height: 16),
                  ],

                  textFormField(
                    context: context,
                    label: 'Period Name',
                    hint: 'e.g., February 2027',
                    isRequired: true,
                    enabled: !_isView && !_lockedInvariant,
                    isReadOnly: _isView,
                    controller: _nameController,
                    onChanged: (_) {
                      if (_nameError == null) return;
                      setState(() {
                        _nameError = null;
                      });
                    },
                    errorText: _nameError ?? _uniqueNameError,
                  ),

                  const SizedBox(height: 12),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: textFormField(
                          context: context,
                          label: 'Start Date',
                          hint: 'dd-mm-yyyy',
                          suffix: Icon(
                            Icons.calendar_month_outlined,
                            color: _startDateError != null ? AppTheme.dangerColor : null,
                          ),
                          isRequired: true,
                          isReadOnly: true,
                          enabled: !_isView && !_lockedInvariant,
                          controller: _startDateController,
                          onTap: () {
                            if (_isView || _lockedInvariant) {
                              return;
                            }
                            else {
                              _pickStartDate(_selectedFiscalYear?.startDate, _selectedFiscalYear?.endDate);
                            }
                          },
                          errorText: _startDateError,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: textFormField(
                          context: context,
                          label: 'End Date',
                          hint: 'dd-mm-yyyy',
                          suffix: Icon(
                            Icons.calendar_month_outlined,
                            color: _endDateError != null ? AppTheme.dangerColor : null,
                          ),
                          isRequired: true,
                          isReadOnly: true,
                          enabled: !_isView && !_lockedInvariant,
                          controller: _endDateController,
                          onTap: () {
                            if (_isView || _lockedInvariant) {
                              return;
                            }
                            else {
                              _pickEndDate(_selectedFiscalYear?.startDate, _selectedFiscalYear?.endDate);
                            }
                          },
                          errorText: _endDateError,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (duration != null) ...[
                    _DurationCard(days: duration),
                    const SizedBox(height: 12),
                  ],

                  SearchFilterDropdown(
                    isDense: false,
                    enabled: !_isView && !_lockedInvariant,
                    label: 'Status',
                    defaultValue: _statusToLabel(_status),
                    selectedValue: !_isView ? _statusToLabel(_status) : null,
                    values: !_isView ? _statusOptions() : const [],
                    onChanged: (value) {
                      final s = _statusFromLabel(value);
                      if (s == null) return;
                      setState(() {
                        _status = s;
                      });
                    },
                    errorText: _statusError,
                  ),

                  const SizedBox(height: 24),

                  const _Guidelines(
                    title: 'Guidelines',
                    items: [
                      'Fiscal periods must be within the fiscal year boundaries',
                      'Period name should be unique within the fiscal year',
                      'Periods should not overlap within the same fiscal year',
                      'Typical periods: months (January 2025) or quarters (Q1 2025)',
                      'LOCKED periods cannot be modified or deleted',
                    ],
                  ),
                ],
              ),
            ),
            if (widget.mode != AccountingConfigurationFiscalPeriodFormMode.view) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _submit,
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: Text(submitLabel),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FiscalYearRangeCard extends StatelessWidget {
  final String range;

  const _FiscalYearRangeCard({required this.range});

  @override
  Widget build(BuildContext context) {
    const instructionsColor = Colors.teal;
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: instructionsColor.withAlpha(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: textColor),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                text: 'Fiscal Year Range: ',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                children: [
                  TextSpan(
                    text: range,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DurationCard extends StatelessWidget {
  final int days;
  const _DurationCard({required this.days});

  @override
  Widget build(BuildContext context) {
    const instructionsColor = Colors.teal;
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: instructionsColor.withAlpha(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: [
          Icon(Icons.timelapse_rounded, color: textColor),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                text: 'Duration: ',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                children: [
                  TextSpan(
                    text: '$days days',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Guidelines extends StatelessWidget {
  final String title;
  final List<String> items;

  const _Guidelines({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    const instructionsColor = Colors.teal;
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: instructionsColor.withAlpha(50),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 20, color: textColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          BulletList(items: items, color: textColor, indent: 12),
        ],
      ),
    );
  }
}
