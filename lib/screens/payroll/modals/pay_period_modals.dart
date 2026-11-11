import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/pay_period_models.dart';
import '../../../providers/payrollProviders/pay_period_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/pay_period_utils.dart';
import '../utils/tax_utils.dart' show TaxDateField;

void _warn(String message) =>
    CustomToast.showToast(message, type: ToastType.warning);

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

/// A short explanation under a form's fields.
class _FormNote extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;

  const _FormNote({required this.icon, required this.text, this.color});

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppTheme.primaryColor;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: accent.withAlpha(24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: accent.withAlpha(70)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(icon, size: 18, color: accent),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// The company a form belongs to, read-only: a period is created for the
/// company the list is showing and never moves between companies.
class _CompanyField extends StatelessWidget {
  final List<PayPeriodCompany> companies;
  final int? companyId;
  final String fallbackName;
  final TextEditingController searchController;

  const _CompanyField({
    required this.companies,
    required this.companyId,
    required this.searchController,
    this.fallbackName = '',
  });

  @override
  Widget build(BuildContext context) {
    // The record's own company may not be among the user's companies; keep it
    // resolvable so the read-only field shows its name.
    final items = List<PayPeriodCompany>.from(companies);
    if (companyId != null &&
        !items.any((c) => c.id == companyId) &&
        fallbackName.isNotEmpty) {
      items.insert(0, PayPeriodCompany(id: companyId!, name: fallbackName));
    }
    return CompanyFilterDropdown<PayPeriodCompany>(
      isRequired: true,
      enabled: false,
      items: items,
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: companyId,
      searchController: searchController,
      filterLocally: true,
      onChanged: (_) {},
    );
  }
}

// ── Form (create / edit) ──────────────────────────────────────────────────────

/// Create and edit form for a pay period. It validates locally and pops the
/// request payload; the caller sends it (`PayPeriodProvider.create…` /
/// `update…`).
///
/// Edit seeds itself from [initial] — the list row carries every editable field.
/// The company is shown read-only and still sent: the update is a full `PUT`.
/// A finalized period's status is locked, as the server refuses to change it.
class PayPeriodFormModal extends StatefulWidget {
  final List<PayPeriodCompany> companies;
  final List<PayPeriodStatusOption> statusOptions;
  final int? defaultCompanyId;
  final PayPeriodModel? initial;

  const PayPeriodFormModal({
    super.key,
    required this.companies,
    required this.statusOptions,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<PayPeriodFormModal> createState() => _PayPeriodFormModalState();
}

class _PayPeriodFormModalState extends State<PayPeriodFormModal> {
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _statusSearchController = TextEditingController();

  int? _companyId;
  String _status = PayPeriodStatus.open;
  DateTime? _startDate;
  DateTime? _endDate;
  DateTime? _paymentDate;

  bool get _statusLocked => widget.initial?.status == PayPeriodStatus.finalized;

  @override
  void initState() {
    super.initState();
    final period = widget.initial;
    if (period == null) {
      _companyId = widget.defaultCompanyId;
    } else {
      _companyId = period.companyId;
      _nameController.text = period.periodName;
      _status = period.status;
      _startDate = period.startDate;
      _endDate = period.endDate;
      _paymentDate = period.paymentDate;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _companySearchController.dispose();
    _statusSearchController.dispose();
    super.dispose();
  }

  bool _before(DateTime a, DateTime b) => DateTime(
    a.year,
    a.month,
    a.day,
  ).isBefore(DateTime(b.year, b.month, b.day));

  void _submit() {
    final name = _nameController.text.trim();
    final start = _startDate;
    final end = _endDate;
    final payment = _paymentDate;

    if (_companyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a period name');
      return;
    }
    if (start == null) {
      _warn('Please choose the start date');
      return;
    }
    if (end == null) {
      _warn('Please choose the end date');
      return;
    }
    if (payment == null) {
      _warn('Please choose the payment date');
      return;
    }
    if (_before(end, start)) {
      _warn('End date cannot be before the start date');
      return;
    }
    if (_before(payment, end)) {
      _warn('Payment date should be on or after the end date');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      'company': _companyId,
      'period_name': name,
      'start_date': payPeriodApiDate(start),
      'end_date': payPeriodApiDate(end),
      'payment_date': payPeriodApiDate(payment),
      'status': _status,
    });
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.initial;

    // A period holding a status the utils no longer lists keeps it selectable.
    final statusItems = List<PayPeriodStatusOption>.from(widget.statusOptions);
    if (!statusItems.any((s) => s.value == _status)) {
      statusItems.add(
        PayPeriodStatusOption(_status, PayPeriodStatus.labelOf(_status)),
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
              title: widget.isEdit ? 'Edit Pay Period' : 'Create Pay Period',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _CompanyField(
                    companies: widget.companies,
                    companyId: _companyId,
                    fallbackName: period?.companyName ?? '',
                    searchController: _companySearchController,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Period Name',
                    hint: 'e.g. January 2026',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _pair(
                    TaxDateField(
                      isRequired: true,
                      allowClear: false,
                      label: 'Start Date',
                      value: _startDate,
                      onChanged: (d) => setState(() => _startDate = d),
                    ),
                    TaxDateField(
                      isRequired: true,
                      allowClear: false,
                      label: 'End Date',
                      value: _endDate,
                      onChanged: (d) => setState(() => _endDate = d),
                    ),
                  ),
                  const SizedBox(height: 16),

                  _pair(
                    TaxDateField(
                      isRequired: true,
                      allowClear: false,
                      label: 'Payment Date',
                      value: _paymentDate,
                      onChanged: (d) => setState(() => _paymentDate = d),
                    ),
                    EntityFilterDropdown<PayPeriodStatusOption>(
                      isRequired: true,
                      enabled: !_statusLocked,
                      label: 'Status',
                      icon: Icons.flag_outlined,
                      defaultValue: 'Select Status',
                      items: statusItems,
                      displayText: (s) => s.label,
                      idOf: (s) => s.value,
                      selectedId: _status,
                      searchController: _statusSearchController,
                      filterLocally: true,
                      onChanged: (value) {
                        if (value is String) setState(() => _status = value);
                        _statusSearchController.clear();
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_statusLocked)
                    const _FormNote(
                      icon: Icons.lock_outline_rounded,
                      color: Colors.orange,
                      text:
                          'This pay period is finalized, so its status can no '
                          'longer be changed.',
                    )
                  else
                    const _FormNote(
                      icon: Icons.info_outline_rounded,
                      text:
                          'Pay periods of a company cannot overlap, and the '
                          'payment date must fall on or after the end date.',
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
                      widget.isEdit ? 'Update Pay Period' : 'Create Pay Period',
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

// ── Generate periods ──────────────────────────────────────────────────────────

/// "Generate Periods": a run of consecutive periods from a start date. Pops
/// `{start_date, periods_count}`; the provider adds the company.
class PayPeriodGenerateModal extends StatefulWidget {
  final List<PayPeriodCompany> companies;
  final int? companyId;

  const PayPeriodGenerateModal({
    super.key,
    required this.companies,
    required this.companyId,
  });

  /// The most the web lets you ask for at once.
  static const int maxPeriods = 60;

  @override
  State<PayPeriodGenerateModal> createState() => _PayPeriodGenerateModalState();
}

class _PayPeriodGenerateModalState extends State<PayPeriodGenerateModal> {
  final _countController = TextEditingController(text: '12');
  final _companySearchController = TextEditingController();
  DateTime? _startDate;

  @override
  void dispose() {
    _countController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  void _submit() {
    final start = _startDate;
    final count = int.tryParse(_countController.text.trim());

    if (start == null) {
      _warn('Please choose the date the first period starts');
      return;
    }
    if (count == null ||
        count < 1 ||
        count > PayPeriodGenerateModal.maxPeriods) {
      _warn(
        'Periods count must be between 1 and '
        '${PayPeriodGenerateModal.maxPeriods}',
      );
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      'start_date': payPeriodApiDate(start),
      'periods_count': count,
    });
  }

  @override
  Widget build(BuildContext context) {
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
              icon: Icons.edit_calendar_outlined,
              title: 'Generate Pay Periods',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _CompanyField(
                    companies: widget.companies,
                    companyId: widget.companyId,
                    searchController: _companySearchController,
                  ),
                  const SizedBox(height: 16),

                  TaxDateField(
                    isRequired: true,
                    allowClear: false,
                    label: 'Start Date',
                    value: _startDate,
                    onChanged: (d) => setState(() => _startDate = d),
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _countController,
                    label: 'Periods Count',
                    hint: 'e.g. 12 for a year of monthly periods',
                    textInputType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                  ),
                  const SizedBox(height: 12),

                  const _FormNote(
                    icon: Icons.info_outline_rounded,
                    text:
                        'Periods follow one another from the start date, each '
                        'as long as the company\'s payroll frequency (Payroll '
                        'Settings) says. A period that would overlap an '
                        'existing one is skipped.',
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.auto_awesome_motion_outlined),
                    label: const Text('Generate Pay Periods'),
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

// ── Bulk status update ────────────────────────────────────────────────────────

/// "Bulk Status Update": one new status for every selected period. Pops the
/// chosen status value.
class PayPeriodBulkStatusModal extends StatefulWidget {
  final List<PayPeriodModel> periods;
  final List<PayPeriodStatusOption> statusOptions;

  const PayPeriodBulkStatusModal({
    super.key,
    required this.periods,
    required this.statusOptions,
  });

  @override
  State<PayPeriodBulkStatusModal> createState() =>
      _PayPeriodBulkStatusModalState();
}

class _PayPeriodBulkStatusModalState extends State<PayPeriodBulkStatusModal> {
  final _statusSearchController = TextEditingController();
  String? _status;

  @override
  void dispose() {
    _statusSearchController.dispose();
    super.dispose();
  }

  void _submit() {
    final status = _status;
    if (status == null) {
      _warn('Please select the new status');
      return;
    }
    Navigator.pop(context, status);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = widget.periods.length;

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
              icon: Icons.published_with_changes_rounded,
              title: 'Bulk Status Update',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _FormNote(
                    icon: Icons.checklist_rounded,
                    text:
                        'You have selected $count pay period'
                        '${count == 1 ? '' : 's'} to update.',
                  ),
                  const SizedBox(height: 12),

                  // Who is about to change — the names, not just a number.
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    constraints: const BoxConstraints(maxHeight: 140),
                    decoration: ShapeDecoration(
                      color: Colors.blueGrey.withAlpha(30),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: count,
                      itemBuilder: (context, index) {
                        final period = widget.periods[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  period.periodName,
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                period.statusLabel,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: payPeriodStatusColor(period.status),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<PayPeriodStatusOption>(
                    isRequired: true,
                    label: 'New Status',
                    icon: Icons.flag_outlined,
                    defaultValue: 'Select Status',
                    items: widget.statusOptions,
                    displayText: (s) => s.label,
                    idOf: (s) => s.value,
                    selectedId: _status,
                    searchController: _statusSearchController,
                    filterLocally: true,
                    onChanged: (value) {
                      setState(() => _status = value as String?);
                      _statusSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('Update Status'),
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

// ── Quick view ────────────────────────────────────────────────────────────────

/// The period's own fields without leaving the list — the web's "View" modal.
/// Opening a period's page (a tap on the card) is the way to its runs and money.
///
/// Watches [PayPeriodProvider]'s quick-view slice; the caller starts
/// `fetchDetail` before showing it. [listed] (the list row) says which record
/// to retry when the load fails.
class PayPeriodDetailsSheet extends StatelessWidget {
  final PayPeriodModel listed;

  const PayPeriodDetailsSheet({super.key, required this.listed});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayPeriodProvider>();
    final detail = provider.detail;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.event_note_outlined,
              title: 'Pay Period Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: switch (provider.detailStatus) {
                DataUiStatus.error => SliverToBoxAdapter(
                  child: _SheetMessage(
                    message:
                        provider.detailError ?? 'Failed to load the pay period',
                    onRetry: () => provider.fetchDetail(listed.id),
                  ),
                ),
                _ when detail == null => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                _ => SliverList.list(children: _body(context, detail)),
              },
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, PayPeriodDetail period) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;

    return [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text('ID: #${period.id}', style: theme.textTheme.labelLarge),
          SolidColorChip(
            label: period.statusLabel,
            color: payPeriodStatusColor(period.status),
            fontSize: chipSize,
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        period.periodName,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 16),

      InfoCardDetailed(
        icon: Icons.date_range_outlined,
        color: AppTheme.primaryColor,
        title: 'Dates',
        rows: [
          InfoRow(
            icon: Icons.event_available_outlined,
            label: 'Start Date',
            value: payPeriodDate(period.startDate),
          ),
          InfoRow(
            icon: Icons.event_busy_outlined,
            label: 'End Date',
            value: payPeriodDate(period.endDate),
          ),
          InfoRow(
            icon: Icons.payments_outlined,
            label: 'Payment Date',
            value: payPeriodDate(period.paymentDate),
          ),
          InfoRow(
            icon: Icons.timelapse_rounded,
            label: 'Days Count',
            value: payPeriodDays(period.daysCount),
          ),
        ],
      ),
      const SizedBox(height: 12),

      InfoCardDetailed(
        icon: Icons.info_outline_rounded,
        color: AppTheme.secondaryColor,
        title: 'Pay Period Information',
        rows: [
          InfoRow(
            icon: Icons.apartment_rounded,
            label: 'Company',
            value: period.companyName.isEmpty
                ? '—'
                : period.companyShortName.isEmpty
                ? period.companyName
                : '${period.companyName} (${period.companyShortName})',
          ),
          InfoRow(
            icon: Icons.calculate_outlined,
            label: 'Processed Date',
            value: payPeriodDate(period.payrollProcessedDate),
          ),
          InfoRow(
            icon: Icons.verified_outlined,
            label: 'Finalized Date',
            value: payPeriodDate(period.payrollFinalizedDate),
          ),
          InfoRow(
            icon: Icons.event_outlined,
            label: 'Created',
            value: payPeriodDateTime(period.createdAt),
          ),
          InfoRow(
            icon: Icons.update_rounded,
            label: 'Last Updated',
            value: payPeriodDateTime(period.updatedAt),
          ),
        ],
      ),
    ];
  }
}

class _SheetMessage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SheetMessage({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
