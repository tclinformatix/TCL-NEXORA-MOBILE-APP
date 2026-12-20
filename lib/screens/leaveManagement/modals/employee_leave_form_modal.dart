import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../providers/leaveManagementProviders/employee_leave_management_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/leave_request_form_widgets.dart';
import '../../../utils/date_formats.dart';

/// Payload popped by [EmployeeLeaveFormModal]. The modal only validates
/// locally and builds this — the caller (list screen for create, details
/// screen for edit) performs the actual create/update API call with its own
/// provider, same division of responsibility as `WorkshiftFormModal`.
class EmployeeLeaveFormResult {
  final String employeeId;
  final int leavePolicyId;
  final String leaveStartDate;
  final String leaveEndDate;
  final String leaveReason;
  final List<PlatformFile> newDocuments;
  final List<int> removedDocumentIds;

  const EmployeeLeaveFormResult({
    required this.employeeId,
    required this.leavePolicyId,
    required this.leaveStartDate,
    required this.leaveEndDate,
    required this.leaveReason,
    this.newDocuments = const [],
    this.removedDocumentIds = const [],
  });
}

class EmployeeLeaveFormModal extends StatefulWidget {
  final bool isEdit;
  final int? leaveRequestId;
  final EmployeeLeaveRequestDetailModel? initialDetails;
  final int? defaultCompanyId;

  const EmployeeLeaveFormModal.create({super.key, this.defaultCompanyId})
    : isEdit = false,
      leaveRequestId = null,
      initialDetails = null;

  const EmployeeLeaveFormModal.edit({
    super.key,
    required this.leaveRequestId,
    required this.initialDetails,
  }) : isEdit = true,
       defaultCompanyId = null;

  @override
  State<EmployeeLeaveFormModal> createState() => _EmployeeLeaveFormModalState();
}

class _EmployeeLeaveFormModalState extends State<EmployeeLeaveFormModal> {
  final _employeeSearchController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _reasonController = TextEditingController();

  Timer? _employeeSearchDebounce;

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedLeavePolicyId;
  DateTime? _startDate;
  DateTime? _endDate;

  List<EmployeeLeaveDocumentModel> _existingDocuments = [];
  final Set<int> _removedDocumentIds = {};
  final List<PlatformFile> _newDocuments = [];

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(_onEmployeeSearchChanged);

    if (widget.isEdit) {
      final details = widget.initialDetails!;
      _selectedEmployeeId = details.employee.employeeId;
      _selectedLeavePolicyId = details.leavePolicy.id;
      _startDate = details.leaveStartDate;
      _endDate = details.leaveEndDate;
      _startDateController.text = _display(_startDate);
      _endDateController.text = _display(_endDate);
      _reasonController.text = details.leaveReason;
      _existingDocuments = List.of(details.documents);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = context.read<EmployeeLeaveManagementProvider>();
        provider.clearPreview();
        _refetchPreview();
      });
    } else {
      final provider = context.read<EmployeeLeaveManagementProvider>();
      _selectedCompanyId =
          widget.defaultCompanyId ?? provider.selectedCompanyId;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
    }
  }

  Future<void> _loadInitialData() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final provider = context.read<EmployeeLeaveManagementProvider>();
    await provider.loadFormEmployees(companyId: companyId);
  }

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeLeaveManagementProvider>().searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
    });
  }

  @override
  void dispose() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  String _display(DateTime? date) =>
      date == null ? '' : dateFormat('dd/MM/yyyy').format(date);

  String _apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  EmployeeLeaveEligiblePolicyModel? get _selectedEligiblePolicy {
    if (widget.isEdit) return null;
    final id = _selectedLeavePolicyId;
    if (id == null) return null;
    final provider = context.read<EmployeeLeaveManagementProvider>();
    for (final policy in provider.eligiblePolicies) {
      if (policy.id == id) return policy;
    }
    return null;
  }

  bool get _allowPreviousDate => widget.isEdit
      ? widget.initialDetails!.leavePolicy.allowPreviousDate
      : (_selectedEligiblePolicy?.allowPreviousDate ?? true);

  bool get _allowDocumentUpload => widget.isEdit
      ? widget.initialDetails!.leavePolicy.allowDocumentUpload
      : (_selectedEligiblePolicy?.allowDocumentUpload ?? false);

  String? get _termsAndConditions => widget.isEdit
      ? widget.initialDetails!.leavePolicy.termsAndConditions
      : _selectedEligiblePolicy?.termsAndConditions;

  Future<void> _onCompanyChanged(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = companyId;
      _selectedEmployeeId = null;
      _selectedLeavePolicyId = null;
    });
    _employeeSearchController.clear();
    final provider = context.read<EmployeeLeaveManagementProvider>();
    provider.clearPolicyBreakdown();
    provider.clearPreview();
    if (companyId != null) {
      await provider.loadFormEmployees(companyId: companyId);
    }
  }

  Future<void> _onEmployeeChanged(String? employeeId) async {
    if (employeeId == _selectedEmployeeId) return;
    setState(() {
      _selectedEmployeeId = employeeId;
      _selectedLeavePolicyId = null;
    });
    final provider = context.read<EmployeeLeaveManagementProvider>();
    provider.clearPolicyBreakdown();
    provider.clearPreview();
    final companyId = _selectedCompanyId;
    if (employeeId != null && companyId != null) {
      await provider.fetchEligiblePolicies(
        companyId: companyId,
        employeeId: employeeId,
      );
    }
  }

  Future<void> _onLeavePolicyChanged(int? leavePolicyId) async {
    if (leavePolicyId == _selectedLeavePolicyId) return;
    setState(() {
      _selectedLeavePolicyId = leavePolicyId;
      _startDate = null;
      _endDate = null;
      _startDateController.clear();
      _endDateController.clear();
    });
    final provider = context.read<EmployeeLeaveManagementProvider>();
    provider.clearPreview();
    final companyId = _selectedCompanyId;
    final employeeId = _selectedEmployeeId;
    if (leavePolicyId != null && companyId != null && employeeId != null) {
      await provider.fetchPolicyBreakdown(
        companyId: companyId,
        leavePolicyId: leavePolicyId,
        employeeId: employeeId,
      );
      await _refetchPreview();
    }
  }

  Future<void> _refetchPreview() async {
    final leavePolicyId = widget.isEdit
        ? widget.initialDetails!.leavePolicy.id
        : _selectedLeavePolicyId;
    final employeeId = widget.isEdit
        ? widget.initialDetails!.employee.employeeId
        : _selectedEmployeeId;
    final start = _startDate;
    final end = _endDate;
    if (leavePolicyId == null ||
        employeeId == null ||
        start == null ||
        end == null) {
      return;
    }
    await context.read<EmployeeLeaveManagementProvider>().fetchPreview(
      leavePolicyId: leavePolicyId,
      employeeId: employeeId,
      leaveStartDate: _apiDate(start),
      leaveEndDate: _apiDate(end),
      leaveRequestId: widget.leaveRequestId,
    );
  }

  Future<void> _pickStartDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: _allowPreviousDate ? DateTime(2000) : DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = _display(picked);
      if (_endDate != null && _endDate!.isBefore(picked)) {
        _endDate = picked;
        _endDateController.text = _display(picked);
      }
    });
    await _refetchPreview();
  }

  Future<void> _pickEndDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate ?? DateTime.now(),
      firstDate:
          _startDate ?? (_allowPreviousDate ? DateTime(2000) : DateTime.now()),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = _display(picked);
    });
    await _refetchPreview();
  }

  void _removeExistingDocument(EmployeeLeaveDocumentModel document) {
    setState(() {
      _existingDocuments.remove(document);
      _removedDocumentIds.add(document.id);
    });
  }

  void _warning(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    if (!widget.isEdit) {
      if (_selectedCompanyId == null) return _warning('Select a company');
      if (_selectedEmployeeId == null) return _warning('Select an employee');
      if (_selectedLeavePolicyId == null) {
        return _warning('Select an eligible leave policy');
      }
    }
    if (_startDate == null) return _warning('Select a start date');
    if (_endDate == null) return _warning('Select an end date');
    if (_endDate!.isBefore(_startDate!)) {
      return _warning('End date cannot be before start date');
    }
    if (_reasonController.text.trim().isEmpty) {
      return _warning('Provide a reason for this leave request');
    }

    final provider = context.read<EmployeeLeaveManagementProvider>();
    final preview = provider.requestPreview;
    if (preview != null && !preview.canSubmit) {
      return _warning(
        preview.blockingReason ?? 'This leave request cannot be submitted',
      );
    }

    final employeeId = widget.isEdit
        ? widget.initialDetails!.employee.employeeId
        : _selectedEmployeeId!;
    final leavePolicyId = widget.isEdit
        ? widget.initialDetails!.leavePolicy.id
        : _selectedLeavePolicyId!;

    Navigator.pop(
      context,
      EmployeeLeaveFormResult(
        employeeId: employeeId,
        leavePolicyId: leavePolicyId,
        leaveStartDate: _apiDate(_startDate!),
        leaveEndDate: _apiDate(_endDate!),
        leaveReason: _reasonController.text.trim(),
        newDocuments: List.unmodifiable(_newDocuments),
        removedDocumentIds: _removedDocumentIds.toList(growable: false),
      ),
    );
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
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Leave Request #${widget.leaveRequestId}'
                  : 'Create Leave Request',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _buildFormFields(context)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFormFields(BuildContext context) {
    final provider = context.watch<EmployeeLeaveManagementProvider>();
    final terms = _termsAndConditions;

    return [
      if (widget.isEdit) ...[
        LeaveFixedSummaryCard(
          employeeText:
              '${widget.initialDetails!.employee.fullName} '
              '(${widget.initialDetails!.employee.employeeId})',
          leaveType: widget.initialDetails!.leavePolicy.leaveType,
        ),
        const SizedBox(height: 16),
      ] else ...[
        CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
          isRequired: true,
          items: provider.companies,
          displayText: (c) => c.name,
          idOf: (c) => c.id,
          selectedId: _selectedCompanyId,
          onChanged: (id) => _onCompanyChanged(id as int?),
        ),
        const SizedBox(height: 16),
        EntityFilterDropdown<EmployeeLeaveEmployeeOptionModel>(
          isRequired: true,
          label: 'Employee',
          icon: Icons.badge_outlined,
          defaultValue: 'Select Employee',
          enabled: _selectedCompanyId != null,
          items: provider.formEmployees,
          displayText: (e) => e.displayName,
          idOf: (e) => e.employeeId,
          selectedId: _selectedEmployeeId,
          searchController: _employeeSearchController,
          isLoading: provider.formEmployeesLoading,
          hasMore: provider.formEmployeesHasMore,
          isLoadingMore: provider.formEmployeesLoadingMore,
          onLoadMore: _selectedCompanyId == null
              ? null
              : () => provider.loadMoreFormEmployees(
                  companyId: _selectedCompanyId!,
                ),
          onChanged: (id) {
            _onEmployeeChanged(id as String?);
            _employeeSearchController.clear();
          },
        ),
        const SizedBox(height: 16),
        EntityFilterDropdown<EmployeeLeaveEligiblePolicyModel>(
          isRequired: true,
          label: 'Eligible Leave Policy',
          icon: Icons.event_note_outlined,
          defaultValue: 'Select Leave Policy',
          enabled: _selectedEmployeeId != null,
          isLoading: provider.eligiblePoliciesStatus == DataUiStatus.loading,
          items: provider.eligiblePolicies,
          displayText: (p) => p.leaveType,
          idOf: (p) => p.id,
          selectedId: _selectedLeavePolicyId,
          onChanged: (id) => _onLeavePolicyChanged(id as int?),
        ),
      ],
      const SizedBox(height: 16),

      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        child:
            (provider.policyBreakdownStatus == DataUiStatus.loaded &&
                provider.policyBreakdown != null &&
                _selectedLeavePolicyId != null)
            ? Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LeaveBalanceBreakdownCard(
                  breakdown: provider.policyBreakdown!,
                ),
              )
            : const SizedBox.shrink(),
      ),

      if (terms != null && terms.isNotEmpty) ...[
        LeavePolicyTermsToggle(
          key: ValueKey(_selectedLeavePolicyId),
          terms: terms,
        ),
        const SizedBox(height: 16),
      ],

      LeaveDateRangeFields(
        startController: _startDateController,
        endController: _endDateController,
        startEnabled: _selectedLeavePolicyId != null,
        endEnabled: _selectedLeavePolicyId != null && _startDate != null,
        onPickStart: _pickStartDate,
        onPickEnd: _pickEndDate,
      ),
      const SizedBox(height: 16),

      LeaveDurationBanner(
        preview: provider.requestPreview,
        isLoading: provider.previewStatus == DataUiStatus.loading,
      ),
      const SizedBox(height: 16),

      CustomTextFormField(
        isRequired: true,
        controller: _reasonController,
        label: 'Reason for Leave',
        hint: 'Provide clear justification for this leave request...',
        minLines: 3,
        maxLines: 6,
      ),
      const SizedBox(height: 16),

      if (_allowDocumentUpload)
        LeaveDocumentsSection(
          isEdit: widget.isEdit,
          existingDocuments: _existingDocuments,
          removedCount: _removedDocumentIds.length,
          newDocuments: _newDocuments,
          onAddDocuments: (files) =>
              setState(() => _newDocuments.addAll(files)),
          onRemoveExisting: _removeExistingDocument,
          onRemoveNew: (file) => setState(() => _newDocuments.remove(file)),
        ),

      const SizedBox(height: 24),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: 12,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              widget.isEdit
                  ? Icons.save_rounded
                  : Icons.event_available_rounded,
            ),
            label: Text(
              widget.isEdit ? 'Save Changes' : 'Create Leave Request',
            ),
          ),
        ],
      ),
    ];
  }
}
