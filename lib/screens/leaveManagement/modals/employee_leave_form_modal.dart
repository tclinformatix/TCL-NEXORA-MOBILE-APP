import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../providers/leaveManagementProviders/employee_leave_management_provider.dart';
import '../../../services/download_manager.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/employee_leave_document_tile.dart';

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

const _allowedDocumentExtensions = ['pdf', 'png', 'jpg', 'jpeg', 'doc', 'docx'];
const _maxDocumentBytes = 5 * 1024 * 1024;

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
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
  bool _showPolicyTerms = false;

  List<EmployeeLeaveDocumentModel> _existingDocuments = [];
  final Set<int> _removedDocumentIds = {};
  final List<PlatformFile> _newDocuments = [];
  final Set<String> _openingDocumentKeys = {};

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
      date == null ? '' : DateFormat('dd/MM/yyyy').format(date);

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
      _showPolicyTerms = false;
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
    final picked = await showDatePicker(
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
    final picked = await showDatePicker(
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

  Future<void> _pickDocuments() async {
    final result = await FilePicker.pickFiles(
      allowMultiple: true,
      withData: kIsWeb,
      type: FileType.custom,
      allowedExtensions: _allowedDocumentExtensions,
    );
    if (result == null || result.files.isEmpty || !mounted) return;

    final oversized = <String>[];
    final accepted = <PlatformFile>[];
    for (final file in result.files) {
      if (file.size > _maxDocumentBytes) {
        oversized.add(file.name);
      } else {
        accepted.add(file);
      }
    }
    setState(() => _newDocuments.addAll(accepted));
    if (oversized.isNotEmpty) {
      CustomToast.showToast(
        '${oversized.join(', ')} exceed${oversized.length == 1 ? 's' : ''} the 5MB limit and was not added',
        type: ToastType.warning,
      );
    }
  }

  void _removeNewDocument(PlatformFile file) {
    setState(() => _newDocuments.remove(file));
  }

  void _removeExistingDocument(EmployeeLeaveDocumentModel document) {
    setState(() {
      _existingDocuments.remove(document);
      _removedDocumentIds.add(document.id);
    });
  }

  Future<void> _viewExistingDocument(
      EmployeeLeaveDocumentModel document,
      ) async {
    final key = 'existing-${document.id}';
    setState(() => _openingDocumentKeys.add(key));
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: document.documentUrl,
        fileName: document.fileName,
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingDocumentKeys.remove(key));
    }
  }

  Future<void> _viewNewDocument(PlatformFile file) async {
    final key = 'new-${identityHashCode(file)}';
    setState(() => _openingDocumentKeys.add(key));
    try {
      await context.read<DownloadManager>().openLocalFile(
        fileName: file.name,
        filePath: file.path,
        bytes: file.bytes,
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingDocumentKeys.remove(key));
    }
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
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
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

    return [
      if (widget.isEdit) ...[
        _fixedEmployeeCard(context, widget.initialDetails!),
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
        child: (provider.policyBreakdownStatus == DataUiStatus.loaded &&
            provider.policyBreakdown != null && _selectedLeavePolicyId != null) ?
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _balanceCard(context, provider.policyBreakdown!),
          ) :
          const SizedBox.shrink(),
      ),

      if (_termsAndConditions != null && _termsAndConditions!.isNotEmpty) ...[
        _policyTermsToggle(context),
        const SizedBox(height: 16),
      ],

      LayoutBuilder(
        builder: (context, constraints) {
          final startField = CustomTextFormField(
            isRequired: true,
            controller: _startDateController,
            label: 'Start Date',
            hint: 'Select date',
            enabled: _selectedLeavePolicyId != null,
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickStartDate,
          );
          final endField = CustomTextFormField(
            isRequired: true,
            controller: _endDateController,
            label: 'End Date',
            hint: 'Select date',
            enabled: _selectedLeavePolicyId != null && _startDate != null,
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickEndDate,
          );
          if (constraints.maxWidth > 500) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: startField),
                const SizedBox(width: 16),
                Expanded(child: endField),
              ],
            );
          }
          return Column(
            children: [startField, const SizedBox(height: 16), endField],
          );
        },
      ),
      const SizedBox(height: 16),

      _durationBanner(context, provider),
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

      if (_allowDocumentUpload) ...[_documentsSection(context)],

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

  Widget _fixedEmployeeCard(
      BuildContext context,
      EmployeeLeaveRequestDetailModel details,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  'EMPLOYEE',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                Text(
                  '${details.employee.fullName} (${details.employee.employeeId})',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 4,
            children: [
              Text(
                'LEAVE TYPE',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              OutlinedChip(
                label: details.leavePolicy.leaveType,
                color: AppTheme.primaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _balanceCard(
      BuildContext context,
      EmployeeLeavePolicyBreakdownModel b,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          GenericChip(
            label: 'Balance Year ${b.year}',
            color: AppTheme.secondaryColor,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _balanceStat(context, 'Entitlement', b.annualLeaveEntitlement),
              _balanceStat(context, 'Carried Over', b.carryForwardBalance),
              _balanceStat(context, 'Taken', b.totalUsedDays),
              _balanceStat(context, 'Balance', b.currentLeaveBalance),
              _balanceStat(context, 'Pending', b.pendingLeaveDays),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: Colors.green.withAlpha(40),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Column(
              children: [
                Text(
                  'USABLE NOW',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${b.usableLeaveDays} Days',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _balanceStat(BuildContext context, String label, int value) {
    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: ShapeDecoration(
        color: Theme.of(context).cardColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 4),
          Text(
            '$value Days',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _policyTermsToggle(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _showPolicyTerms = !_showPolicyTerms),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'View Policy Terms',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                _showPolicyTerms
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: AppTheme.primaryColor,
                size: 18,
              ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _showPolicyTerms
              ? Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: ShapeDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _termsAndConditions ?? '',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                )
              : const SizedBox.shrink(),
          ),
        ),

      ],
    );
  }

  Widget _durationBanner(
      BuildContext context,
      EmployeeLeaveManagementProvider provider,
      ) {
    final preview = provider.requestPreview;
    final isLoading = provider.previewStatus == DataUiStatus.loading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: ShapeDecoration(
            color: AppTheme.primaryColor.withAlpha(30),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.event_note_rounded, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Requested duration (working days)',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Text(
                  preview == null
                      ? '—'
                      : '${preview.leaveDays} Day${preview.leaveDays == 1 ? '' : 's'}',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
            ],
          ),
        ),
        if (preview != null && !preview.canSubmit)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: ShapeDecoration(
              color: AppTheme.dangerColor.withAlpha(30),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppTheme.dangerColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    preview.blockingReason ??
                        'This leave request cannot be submitted',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppTheme.dangerColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _documentsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.isEdit
                    ? 'Existing Attached Documents'
                    : 'Attach Supporting Documents',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            Text(
              'PDF, PNG, JPG, DOC (Max 5MB)',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.isEdit) ...[
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final doc in _existingDocuments)...[
                  EmployeeLeaveDocumentTile(
                    fileName: doc.fileName,
                    extension: employeeLeaveFileExtension(doc.fileName),
                    networkImageUrl: doc.documentUrl,
                    trailingBadge: GenericChip(
                      label: 'Existing',
                      color: Colors.blue,
                      fontSize: Theme.of(context).textTheme.labelMedium?.fontSize,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    ),
                    onView: () => _viewExistingDocument(doc),
                    onRemove: () => _removeExistingDocument(doc),
                    isOpening: _openingDocumentKeys.contains('existing-${doc.id}'),
                  ),
                ],
              ],
            )
          ),

          if (_existingDocuments.isEmpty)
            Text(
              'No existing documents',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          if (_removedDocumentIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: ShapeDecoration(
                color: AppTheme.dangerColor.withAlpha(30),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: AppTheme.dangerColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_removedDocumentIds.length} document${_removedDocumentIds.length == 1 ? '' : 's'} marked for removal',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
                  Text(
                    'will be deleted on save',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Upload Additional Documents',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: _pickDocuments,
          icon: const Icon(Icons.attach_file_rounded),
          label: const Text('Choose Files'),
        ),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final file in _newDocuments)
                EmployeeLeaveDocumentTile(
                  fileName: file.name,
                  extension: file.extension ?? '',
                  subtitle: _formatFileSize(file.size),
                  trailingBadge: GenericChip(
                    label: 'New',
                    color: Colors.green,
                    fontSize: Theme.of(context).textTheme.labelMedium?.fontSize,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  ),
                  localImageBytes: file.bytes,
                  localImagePath: file.path,
                  onView: () => _viewNewDocument(file),
                  onRemove: () => _removeNewDocument(file),
                  isOpening: _openingDocumentKeys.contains(
                    'new-${identityHashCode(file)}',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
