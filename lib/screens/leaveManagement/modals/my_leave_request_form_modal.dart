import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../providers/leaveManagementProviders/my_leave_request_form_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/leave_request_form_widgets.dart';
import '../../../utils/date_formats.dart';

/// Payload popped by [MyLeaveRequestFormModal]. The modal only validates
/// locally and builds this — the caller (list screen for create, details
/// screen for edit) performs the actual API call with its own provider.
class MyLeaveRequestFormResult {
  final int leavePolicyId;
  final String leaveStartDate;
  final String leaveEndDate;
  final String leaveReason;
  final List<PlatformFile> newDocuments;
  final List<int> removedDocumentIds;

  const MyLeaveRequestFormResult({
    required this.leavePolicyId,
    required this.leaveStartDate,
    required this.leaveEndDate,
    required this.leaveReason,
    this.newDocuments = const [],
    this.removedDocumentIds = const [],
  });
}

/// Create / edit form for the signed-in employee's own leave request.
///
/// The self-service counterpart of `EmployeeLeaveFormModal`: no employee to
/// pick (it is always the requester), and the policy options are the utils
/// `leave` list for the chosen company rather than an eligibility lookup. The
/// company is never submitted — it only scopes the policy list and balance
/// breakdown, exactly like the other company-scoped forms in the app. In edit
/// mode the policy is fixed and the company is not shown.
class MyLeaveRequestFormModal extends StatefulWidget {
  final bool isEdit;
  final int? leaveRequestId;
  final EmployeeLeaveRequestDetailModel? initialDetails;
  final List<EmployeeLeaveCompanyModel> companies;
  final int? defaultCompanyId;

  /// A day the reader had already picked (create only): both dates open on it,
  /// locked until a policy is chosen.
  final DateTime? initialDate;

  const MyLeaveRequestFormModal.create({
    super.key,
    required this.companies,
    this.defaultCompanyId,
    this.initialDate,
  }) : isEdit = false,
       leaveRequestId = null,
       initialDetails = null;

  const MyLeaveRequestFormModal.edit({
    super.key,
    required this.leaveRequestId,
    required this.initialDetails,
  }) : isEdit = true,
       companies = const [],
       defaultCompanyId = null,
       initialDate = null;

  @override
  State<MyLeaveRequestFormModal> createState() =>
      _MyLeaveRequestFormModalState();
}

class _MyLeaveRequestFormModalState extends State<MyLeaveRequestFormModal> {
  final _policySearchController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _reasonController = TextEditingController();

  Timer? _policySearchDebounce;

  int? _selectedCompanyId;
  int? _selectedLeavePolicyId;

  /// Kept separately from the provider's (searchable) option list so the
  /// policy's terms / flags survive a server-side search that no longer
  /// returns it.
  EmployeeLeaveEligiblePolicyModel? _selectedPolicy;
  DateTime? _startDate;
  DateTime? _endDate;

  List<EmployeeLeaveDocumentModel> _existingDocuments = [];
  final Set<int> _removedDocumentIds = {};
  final List<PlatformFile> _newDocuments = [];

  @override
  void initState() {
    super.initState();
    final form = context.read<MyLeaveRequestFormProvider>();
    form.reset();

    if (widget.isEdit) {
      final details = widget.initialDetails!;
      _selectedLeavePolicyId = details.leavePolicy.id;
      _startDate = details.leaveStartDate;
      _endDate = details.leaveEndDate;
      _startDateController.text = _display(_startDate);
      _endDateController.text = _display(_endDate);
      _reasonController.text = details.leaveReason;
      _existingDocuments = List.of(details.documents);
      WidgetsBinding.instance.addPostFrameCallback((_) => _refetchPreview());
    } else {
      _policySearchController.addListener(_onPolicySearchChanged);
      final defaultId = widget.defaultCompanyId;
      _selectedCompanyId =
          defaultId != null && widget.companies.any((c) => c.id == defaultId)
          ? defaultId
          : widget.companies.firstOrNull?.id;
      _setDates(widget.initialDate);
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadPolicies());
    }
  }

  @override
  void dispose() {
    _policySearchDebounce?.cancel();
    _policySearchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadPolicies() async {
    final companyId = _selectedCompanyId;
    if (!mounted || companyId == null) return;
    await context.read<MyLeaveRequestFormProvider>().loadPolicies(
      companyId: companyId,
    );
  }

  void _onPolicySearchChanged() {
    _policySearchDebounce?.cancel();
    _policySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _selectedCompanyId == null) return;
      context.read<MyLeaveRequestFormProvider>().searchPolicies(
        _policySearchController.text,
      );
    });
  }

  String _display(DateTime? date) =>
      date == null ? '' : dateFormat('dd/MM/yyyy').format(date);

  String _apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  bool get _allowPreviousDate => widget.isEdit
      ? widget.initialDetails!.leavePolicy.allowPreviousDate
      : (_selectedPolicy?.allowPreviousDate ?? true);

  bool get _allowDocumentUpload => widget.isEdit
      ? widget.initialDetails!.leavePolicy.allowDocumentUpload
      : (_selectedPolicy?.allowDocumentUpload ?? false);

  String? get _termsAndConditions => widget.isEdit
      ? widget.initialDetails!.leavePolicy.termsAndConditions
      : _selectedPolicy?.termsAndConditions;

  /// The provider's options plus the current selection, so the dropdown can
  /// still show the picked policy after a search replaced the loaded page.
  List<EmployeeLeaveEligiblePolicyModel> _policyItems(
    MyLeaveRequestFormProvider form,
  ) {
    final selected = _selectedPolicy;
    if (selected == null || form.policies.any((p) => p.id == selected.id)) {
      return form.policies;
    }
    return [selected, ...form.policies];
  }

  Future<void> _onCompanyChanged(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = companyId;
      _selectedLeavePolicyId = null;
      _selectedPolicy = null;
      _setDates(widget.initialDate);
    });
    _policySearchController.clear();
    final form = context.read<MyLeaveRequestFormProvider>();
    form.clearBreakdown();
    form.clearPreview();
    if (companyId != null) await _loadPolicies();
  }

  Future<void> _onLeavePolicyChanged(int? leavePolicyId) async {
    if (leavePolicyId == _selectedLeavePolicyId) return;
    final form = context.read<MyLeaveRequestFormProvider>();
    setState(() {
      _selectedLeavePolicyId = leavePolicyId;
      _selectedPolicy = leavePolicyId == null
          ? null
          : _policyItems(form).where((p) => p.id == leavePolicyId).firstOrNull;
      _dropRefusedDates();
    });
    form.clearPreview();
    final companyId = _selectedCompanyId;
    if (leavePolicyId != null && companyId != null) {
      await form.fetchBreakdown(
        companyId: companyId,
        leavePolicyId: leavePolicyId,
      );
    } else {
      form.clearBreakdown();
    }
    await _refetchPreview();
  }

  void _setDates(DateTime? date) {
    _startDate = date;
    _endDate = date;
    _startDateController.text = _display(date);
    _endDateController.text = _display(date);
  }

  /// Dates survive a change of policy, as on the web, unless the new one
  /// refuses a day already gone.
  void _dropRefusedDates() {
    final start = _startDate;
    if (start == null || _allowPreviousDate) return;
    if (start.isBefore(DateUtils.dateOnly(DateTime.now()))) _setDates(null);
  }

  Future<void> _refetchPreview() async {
    if (!mounted) return;
    final leavePolicyId = widget.isEdit
        ? widget.initialDetails!.leavePolicy.id
        : _selectedLeavePolicyId;
    final start = _startDate;
    final end = _endDate;
    if (leavePolicyId == null || start == null || end == null) return;
    await context.read<MyLeaveRequestFormProvider>().fetchPreview(
      leavePolicyId: leavePolicyId,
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
      if (_selectedLeavePolicyId == null) {
        return _warning('Select a leave policy');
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

    final preview = context.read<MyLeaveRequestFormProvider>().preview;
    if (preview != null && !preview.canSubmit) {
      return _warning(
        preview.blockingReason ?? 'This leave request cannot be submitted',
      );
    }

    Navigator.pop(
      context,
      MyLeaveRequestFormResult(
        leavePolicyId: widget.isEdit
            ? widget.initialDetails!.leavePolicy.id
            : _selectedLeavePolicyId!,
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
    final form = context.watch<MyLeaveRequestFormProvider>();
    final terms = _termsAndConditions;

    return [
      if (widget.isEdit) ...[
        LeaveFixedSummaryCard(
          leaveType: widget.initialDetails!.leavePolicy.leaveType,
        ),
        const SizedBox(height: 16),
      ] else ...[
        CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
          isRequired: true,
          items: widget.companies,
          displayText: (c) => c.name,
          idOf: (c) => c.id,
          selectedId: _selectedCompanyId,
          onChanged: (id) => _onCompanyChanged(id as int?),
        ),
        const SizedBox(height: 16),
        EntityFilterDropdown<EmployeeLeaveEligiblePolicyModel>(
          isRequired: true,
          label: 'Leave Policy',
          icon: Icons.event_note_outlined,
          defaultValue: 'Select Leave Policy',
          enabled: _selectedCompanyId != null,
          isLoading: form.policiesLoading,
          items: _policyItems(form),
          displayText: (p) => p.leaveType,
          idOf: (p) => p.id,
          selectedId: _selectedLeavePolicyId,
          searchController: _policySearchController,
          hasMore: form.policiesHasMore,
          isLoadingMore: form.policiesLoadingMore,
          onLoadMore: form.loadMorePolicies,
          onChanged: (id) {
            _onLeavePolicyChanged(id as int?);
            _policySearchController.clear();
          },
        ),
      ],
      const SizedBox(height: 16),

      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        child:
            (!widget.isEdit &&
                form.breakdownStatus == DataUiStatus.loaded &&
                form.breakdown != null &&
                _selectedLeavePolicyId != null)
            ? Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LeaveBalanceBreakdownCard(breakdown: form.breakdown!),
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
        preview: form.preview,
        isLoading: form.previewStatus == DataUiStatus.loading,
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
