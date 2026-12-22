import 'dart:developer';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/bullet_list.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/accounting/configuration/accounting_config_fiscal_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../utils/date_formats.dart';

enum AccountingConfigurationFiscalYearFormMode { create, edit, view }

class AccountingConfigurationFiscalYearFormModal extends StatefulWidget {
  final AccountingConfigurationFiscalYearFormMode mode;
  final String companyUuid;
  final FiscalYearModel? initialFiscalYear;

  const AccountingConfigurationFiscalYearFormModal({
    super.key,
    required this.mode,
    required this.companyUuid,
    this.initialFiscalYear,
  });

  @override
  State<AccountingConfigurationFiscalYearFormModal> createState() => _AccountingConfigurationFiscalYearFormModalState();
}

class _AccountingConfigurationFiscalYearFormModalState extends State<AccountingConfigurationFiscalYearFormModal> {
  DateTime? _startDate;
  DateTime? _endDate;
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();

  bool _isActive = false;
  bool _isClosed = false;

  String? _startDateError;
  String? _endDateError;
  String? _isActiveError;

  bool get _isView => widget.mode == AccountingConfigurationFiscalYearFormMode.view;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialFiscalYear?.startDate;
    _endDate = widget.initialFiscalYear?.endDate;
    _startDateController.text = _formatDate(_startDate);
    _endDateController.text = _formatDate(_endDate);
    _isActive = widget.initialFiscalYear?.isActive ?? false;
    _isClosed = widget.initialFiscalYear?.isClosed ?? false;
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    return dateFormat('dd-MM-yyyy').format(d);
  }

  int? _durationDays() {
    if (_startDate == null || _endDate == null) return null;
    return _endDate!.difference(_startDate!).inDays + 1;
  }

  Future<void> setApiErrorsFromMessage(String? message) async {
    if (message == null) return;

    // Example message:
    // "An unexpected error occurred.start_date: ... | end_date: ..."
    const startKey = 'start_date:';
    const endKey = 'end_date:';
    const uniqueActiveKeys = ['is_active', 'unique'];

    String? startErr;
    String? endErr;
    String? uniqueActiveErr;

    if (message.contains(startKey)) {
      final after = message.split(startKey)[1];
      startErr = after.split('|').first.trim();
    }
    if (message.contains(endKey)) {
      final after = message.split(endKey)[1];
      endErr = after.split('|').first.trim();
    }
    if (uniqueActiveKeys.any((k) => message.contains(k))) {
      uniqueActiveErr = 'Only one fiscal year can be active per company';
    }
    if (startErr == null && endErr == null && uniqueActiveErr == null && message.isNotEmpty) {
      CustomToast.showToast(
        message,
        type: ToastType.error
      );
      return;
    }

    setState(() {
      _startDateError = startErr;
      _endDateError = endErr;
      _isActiveError = uniqueActiveErr;
    });
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _startDate ?? widget.initialFiscalYear?.startDate ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = _formatDate(picked);
      _startDateError = null;
    });
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _endDate ?? widget.initialFiscalYear?.endDate ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = _formatDate(picked);
      _endDateError = null;
    });
  }

  String? _validateStartDate() {
    if (_startDate == null) return 'This field is required';
    return null;
  }

  String? _validateEndDate() {
    if (_endDate == null) return 'This field is required';
    if (_startDate != null && _endDate!.isBefore(_startDate!)) {
      return 'End date cannot be before start date';
    }
    return null;
  }

  Future<void> _submit() async {
    setState(() {
      _startDateError = null;
      _endDateError = null;
      _isActiveError = null;
    });

    final startErr = _validateStartDate();
    final endErr = _validateEndDate();

    if (startErr != null || endErr != null || _isActiveError != null) {
      setState(() {
        _startDateError = startErr;
        _endDateError = endErr;
        _isActiveError = _isActiveError;
      });
      return;
    }

    // UX invariant: cannot close while active
    if (_isActive && _isClosed) {
      setState(() {
        _endDateError = 'Active fiscal years cannot be closed';
        _isClosed = false;
      });
      return;
    }

    log(
      'Fiscal year submit: start=${_startDate?.toIso8601String()} end=${_endDate?.toIso8601String()} active=$_isActive closed=$_isClosed',
      name: 'AccountingConfigurationFiscalYearFormModal.submit',
    );

    final provider = context.read<AccountingConfigurationProvider>();

    try {
      if (widget.mode == AccountingConfigurationFiscalYearFormMode.create) {
        await provider.createFiscalYear(
          companyUuid: widget.companyUuid,
          startDate: _startDate!,
          endDate: _endDate!,
          isActive: _isActive,
          isClosed: _isClosed,
        );
        if (!mounted) return;
        Navigator.pop(context);
        return;
      }

      if (widget.mode == AccountingConfigurationFiscalYearFormMode.edit) {
        final existing = widget.initialFiscalYear;
        if (existing == null) return;

        await provider.updateFiscalYear(
          fiscalYearId: existing.id,
          startDate: _startDate != existing.startDate ? _startDate : null,
          endDate: _endDate != existing.endDate ? _endDate : null,
          isActive: _isActive != existing.isActive ? _isActive : null,
          isClosed: _isClosed != existing.isClosed ? _isClosed : null,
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
    final title = widget.mode == AccountingConfigurationFiscalYearFormMode.create
        ? 'Add Fiscal Year'
        : widget.mode == AccountingConfigurationFiscalYearFormMode.edit
            ? 'Edit Fiscal Year'
            : 'Fiscal Year Details';

    final submitLabel = widget.mode == AccountingConfigurationFiscalYearFormMode.create
        ? 'Create Fiscal Year'
        : 'Update Fiscal Year';

    final duration = _durationDays();

    final activeClosingBlocked = _isActive && _isClosed;

    if (activeClosingBlocked) {
      // Ensure state stays valid.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _isClosed = false;
        });
      });
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.mode == AccountingConfigurationFiscalYearFormMode.edit
                  ? Icons.edit_outlined
                  : Icons.calendar_month_outlined,
              title: title,
              onClose: () {
                Navigator.pop(context);
              },
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: CustomTextFormField(
                          label: 'Start Date',
                          hint: 'dd-mm-yyyy',
                          suffix: Icon(
                              Icons.calendar_month_outlined,
                              color: _endDateError != null ? AppTheme.dangerColor : null
                          ),
                          isRequired: true,
                          isReadOnly: true,
                          enabled: !_isView,
                          controller: _startDateController,
                          onTap: _isView ? null : _pickStartDate,
                          errorText: _startDateError,
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: CustomTextFormField(
                          label: 'End Date',
                          hint: 'dd-mm-yyyy',
                          suffix: Icon(
                              Icons.calendar_month_outlined,
                              color: _endDateError != null ? AppTheme.dangerColor : null
                          ),
                          isRequired: true,
                          isReadOnly: true,
                          enabled: !_isView,
                          controller: _endDateController,
                          onTap: _isView ? null : _pickEndDate,
                          errorText: _endDateError,
                        ),
                      ),
                    ],
                  ),

                  // textFormField(
                  //   context: context,
                  //   label: 'Start Date',
                  //   hint: 'dd-mm-yyyy',
                  //   suffix: Icon(
                  //     Icons.calendar_month_outlined,
                  //     color: _endDateError != null ? AppTheme.dangerColor : null
                  //   ),
                  //   isRequired: true,
                  //   isReadOnly: true,
                  //   enabled: !_isView,
                  //   controller: _startDateController,
                  //   onTap: _isView ? null : _pickStartDate,
                  //   errorText: _startDateError,
                  // ),
                  // const SizedBox(height: 12),
                  // textFormField(
                  //   context: context,
                  //   label: 'End Date',
                  //   hint: 'dd-mm-yyyy',
                  //   suffix: Icon(
                  //     Icons.calendar_month_outlined,
                  //     color: _endDateError != null ? AppTheme.dangerColor : null
                  //   ),
                  //   isRequired: true,
                  //   isReadOnly: true,
                  //   enabled: !_isView,
                  //   controller: _endDateController,
                  //   onTap: _isView ? null : _pickEndDate,
                  //   errorText: _endDateError,
                  // ),

                  const SizedBox(height: 16),

                  if (duration != null) ...[
                    _DurationCard(days: duration),
                    const SizedBox(height: 12),
                  ],

                  _SwitchField(
                    title: 'Active Fiscal Year',
                    subtitle: 'Only one fiscal year can be active per company',
                    value: _isActive,
                    enabled: !_isView,
                    onChanged: (v) {
                      setState(() {
                        _isActive = v;
                        if (_isActive) {
                          _isClosed = false;
                        }
                        _isActiveError = null;
                      });
                    },
                  ),

                  if (_isActiveError != null) ...[
                    const SizedBox(height: 4),

                    Text(
                      _isActiveError!,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  _SwitchField(
                    title: 'Closed Fiscal Year',
                    subtitle: 'Closed fiscal years cannot be modified',
                    value: _isClosed,
                    enabled: !_isView && !_isActive,
                    onChanged: _isActive
                        ? null
                        : (v) {
                      setState(() {
                        _isClosed = v;
                      });
                    },
                  ),

                  if (!_isView && _isActive) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Active fiscal years cannot be closed.',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: AppTheme.dangerColor,
                          ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  const _Guidelines(
                    title: 'Guidelines',
                    items: [
                      'Fiscal years should not overlap within the same company',
                      'Only one fiscal year can be active at a time per company',
                      'A typical fiscal year is 365 days (12 months)',
                      'Closed fiscal years cannot be edited or deleted',
                      'Active fiscal years cannot be deleted',
                    ],
                  ),
                ],
              ),
            ),
            if (widget.mode != AccountingConfigurationFiscalYearFormMode.view) ...[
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

class _SwitchField extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool>? onChanged;

  const _SwitchField({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: value,
          onChanged: enabled ? (v) => onChanged?.call(v ?? false) : null,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ],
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
