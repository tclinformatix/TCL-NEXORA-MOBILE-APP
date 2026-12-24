import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/working_location_transfer_models.dart';
import '../../../providers/employeeProviders/working_location_transfer_form_provider.dart';
import '../../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Create and edit form for a working location transfer, for HR and for the
/// employee. It validates locally, then saves through [onSave] (the list
/// provider's `createTransfer`, the details provider's `updateTransfer`) and
/// stays open until that succeeds, so a rejected save keeps what was typed. It
/// pops with what [onSave] returned.
///
/// A transfer names the destination location, the day it takes effect and the
/// employee's reason. The destination list is the company's paged, server-searched
/// one and lives in a provider owned by this form
/// ([WorkingLocationTransferFormProvider]). The current location is the
/// employee's own and never sent.
///
/// [forHr] is Employee Working Location Transfer Management: the effective date
/// may be in the past (the employee's may not, unless an edit leaves the saved
/// date alone) and an edit says whose transfer it is. Handing the form an
/// [employeeSource] is HR's create form, which first shows the company (it only
/// scopes the lookups and is never submitted, so it is read-only) and picks the
/// employee.
class WorkingLocationTransferFormModal extends StatelessWidget {
  final WorkingLocationTransferLocationSource locationSource;
  final WorkingLocationTransferEmployeeSource? employeeSource;

  /// The company whose locations (and employees) the form lists.
  final int? companyId;

  /// HR's create form shows the company it is filing under.
  final List<EmployeeCompanyOption> companies;
  final bool forHr;
  final WorkingLocationTransferDetail? initial;

  /// Sends the form. Null means the save failed (the caller has said why) and
  /// the form stays open; anything else closes it with that value.
  final Future<Object?> Function(WorkingLocationTransferFormData data) onSave;

  const WorkingLocationTransferFormModal({
    super.key,
    required this.locationSource,
    required this.onSave,
    this.employeeSource,
    required this.companyId,
    this.companies = const [],
    this.forHr = false,
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => WorkingLocationTransferFormProvider(
        locationSource: locationSource,
        employeeSource: initial == null ? employeeSource : null,
        companyId: companyId,
      ),
      child: _TransferForm(
        companyId: companyId,
        companies: companies,
        forHr: forHr,
        pickEmployee: initial == null && employeeSource != null,
        initial: initial,
        onSave: onSave,
      ),
    );
  }
}

class _TransferForm extends StatefulWidget {
  final int? companyId;
  final List<EmployeeCompanyOption> companies;
  final bool forHr;
  final bool pickEmployee;
  final WorkingLocationTransferDetail? initial;
  final Future<Object?> Function(WorkingLocationTransferFormData data) onSave;

  const _TransferForm({
    required this.companyId,
    required this.companies,
    required this.forHr,
    required this.pickEmployee,
    required this.initial,
    required this.onSave,
  });

  @override
  State<_TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends State<_TransferForm> {
  final _dateController = TextEditingController();
  final _reasonController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _locationSearchController = TextEditingController();

  final Map<TextEditingController, Timer?> _timers = {};
  final Map<TextEditingController, String> _searched = {};

  WorkingLocationTransferEmployeeOption? _employee;
  int? _locationId;
  DateTime? _date;
  bool _saving = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();

    // SearchableDropdown's search box has no onChanged of its own, so each
    // server search is driven by listening on its controller.
    _bind(_employeeSearchController, (p, q) => p.searchEmployees(q));
    _bind(_locationSearchController, (p, q) => p.searchLocations(q));

    final record = widget.initial;
    if (record != null) {
      _locationId = record.transferredLocation?.id;
      _setDate(record.transferDate);
      _reasonController.text = record.reason;
    } else {
      _setDate(employeeToday());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WorkingLocationTransferFormProvider>().load();
    });
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer?.cancel();
    }
    _dateController.dispose();
    _reasonController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _locationSearchController.dispose();
    super.dispose();
  }

  void _bind(
    TextEditingController controller,
    Future<void> Function(WorkingLocationTransferFormProvider, String) search,
  ) {
    controller.addListener(() {
      _timers[controller]?.cancel();
      _timers[controller] = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        final text = controller.text.trim();
        // A pick empties the box; that only needs a search when the list was
        // last searched for something.
        if (text == (_searched[controller] ?? '')) return;
        _searched[controller] = text;
        search(context.read<WorkingLocationTransferFormProvider>(), text);
      });
    });
  }

  void _setDate(DateTime? date) {
    _date = date;
    _dateController.text = date == null ? '' : employeeApiDate(date);
  }

  /// [loaded] plus the record's own destination when the loaded page doesn't hold
  /// it (it may be on a later page, or no longer listed).
  List<WorkingLocationTransferLocation> _withOwnLocation(
    List<WorkingLocationTransferLocation> loaded,
  ) {
    final own = widget.initial?.transferredLocation;
    if (own == null || loaded.any((l) => l.id == own.id)) return loaded;
    return [own, ...loaded];
  }

  Future<void> _pickDate() async {
    final today = employeeToday();
    final current = _date;
    // The employee can't schedule a transfer in the past — unless an edit keeps
    // the date it already has. HR files after the fact, so any date will do.
    final DateTime first;
    if (widget.forHr) {
      first = DateTime(2000);
    } else {
      first = current != null && current.isBefore(today) ? current : today;
    }
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _setDate(picked));
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  Future<void> _submit() async {
    if (_saving) return;
    final date = _date;
    final reason = _reasonController.text.trim();
    final unchangedDate =
        _isEdit && date != null && date == widget.initial?.transferDate;

    String? problem;
    if (widget.pickEmployee && _employee == null) {
      problem = 'Please select an employee';
    } else if (_locationId == null) {
      problem = 'Please select the destination working location';
    } else if (_isEdit && _locationId == widget.initial?.currentLocation?.id) {
      problem = 'The employee is already working at the selected location';
    } else if (date == null) {
      problem = 'Please select the transfer date';
    } else if (!widget.forHr &&
        date.isBefore(employeeToday()) &&
        !unchangedDate) {
      problem = 'The transfer date cannot be in the past';
    } else if (reason.isEmpty) {
      problem = 'Please give the reason for the transfer';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    setState(() => _saving = true);
    final result = await widget.onSave(
      WorkingLocationTransferFormData(
        employeeId: widget.pickEmployee ? _employee!.employeeId : null,
        transferredLocationId: _locationId!,
        transferDate: date!,
        reason: reason,
      ),
    );
    if (!mounted) return;
    if (result == null) {
      setState(() => _saving = false);
      return;
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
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
                  ? 'Edit Working Location Transfer'
                  : 'New Working Location Transfer',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<WorkingLocationTransferFormProvider>();
    final theme = Theme.of(context);
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final locations = _withOwnLocation(provider.locations);
    final record = widget.initial;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (record != null) ...[
            _FixedSummary(
              employee: widget.forHr ? record.employee : null,
              currentLocation: record.currentLocation,
            ),
            const SizedBox(height: 16),
          ],

          if (widget.pickEmployee) ...[
            if (widget.companies.isNotEmpty) ...[
              CompanyFilterDropdown<EmployeeCompanyOption>(
                isRequired: true,
                enabled: false,
                items: widget.companies,
                displayText: (c) => c.name,
                idOf: (c) => c.id,
                selectedId: widget.companyId,
                searchController: _companySearchController,
                filterLocally: true,
                onChanged: (_) {},
              ),
              const SizedBox(height: 16),
            ],
            EntityFilterDropdown<WorkingLocationTransferEmployeeOption>(
              isRequired: true,
              label: 'Employee',
              icon: Icons.person_outline_rounded,
              defaultValue: 'Select Employee',
              items: provider.employees,
              displayText: (e) => e.label,
              idOf: (e) => e.employeeId,
              selectedId: _employee?.employeeId,
              searchController: _employeeSearchController,
              isLoading: loading,
              hasMore: provider.employeesHasMore,
              isLoadingMore: provider.employeesLoadingMore,
              onLoadMore: provider.loadMoreEmployees,
              onChanged: (id) {
                WorkingLocationTransferEmployeeOption? picked;
                for (final e in provider.employees) {
                  if (e.employeeId == id) picked = e;
                }
                setState(() => _employee = picked);
                _employeeSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ],

          EntityFilterDropdown<WorkingLocationTransferLocation>(
            isRequired: true,
            label: 'Destination Working Location',
            icon: Icons.location_on_outlined,
            defaultValue: 'Select Destination Location',
            items: locations,
            displayText: (l) => l.label,
            idOf: (l) => l.id,
            selectedId: _locationId,
            searchController: _locationSearchController,
            isLoading: loading,
            hasMore: provider.locationsHasMore,
            isLoadingMore: provider.locationsLoadingMore,
            onLoadMore: provider.loadMoreLocations,
            onChanged: (id) {
              setState(() => _locationId = id as int?);
              _locationSearchController.clear();
            },
          ),
          if (provider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                provider.error!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _dateController,
            label: 'Transfer Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickDate,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _reasonController,
            label: 'Reason & Justification',
            hint: widget.forHr
                ? 'The business or operational reason for this transfer'
                : 'Why you are asking to move (project relocation, personal '
                      'grounds, site requirements…)',
            minLines: 3,
            maxLines: 6,
            inputFormatters: [
              LengthLimitingTextInputFormatter(
                workingLocationTransferMaxReasonLength,
              ),
            ],
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
            label: Text(_isEdit ? 'Save Changes' : 'Create Transfer'),
          ),
        ],
      ),
    );
  }
}

/// What an edit can't change: whose transfer it is (HR's page only) and where the
/// employee works now.
class _FixedSummary extends StatelessWidget {
  final WorkingLocationTransferEmployee? employee;
  final WorkingLocationTransferLocation? currentLocation;

  const _FixedSummary({required this.employee, required this.currentLocation});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final who = employee;
    final from = currentLocation;
    if ((who == null || who.fullName.isEmpty) && from == null) {
      return const SizedBox.shrink();
    }
    Widget line(String title, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(title, style: textTheme.labelMedium),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: context.statusColors.fill(StatusTone.neutral),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (who != null && who.fullName.isNotEmpty)
            line('Employee', who.displayName),
          if (from != null) line('Current Location', from.label),
        ],
      ),
    );
  }
}
