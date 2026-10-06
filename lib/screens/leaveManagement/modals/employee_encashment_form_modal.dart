import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../models/leaveManagement/my_encashment_request_models.dart';
import '../../../providers/leaveManagementProviders/employee_encashment_management_provider.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/encashment_request_form_widgets.dart';
import '../utils/leave_request_form_widgets.dart';
import '../utils/my_leave_balance_widgets.dart';
import 'my_encashment_request_form_modal.dart';

/// What the HR form hands back: the caller does the create / update API call.
/// [employeeId] is the employee the request is for (fixed when editing).
class EmployeeEncashmentFormResult extends MyEncashmentFormResult {
  final String employeeId;

  const EmployeeEncashmentFormResult({
    required this.employeeId,
    required super.numberOfDays,
    required super.employeeComments,
  });
}

/// Create / update form for an employee's leave-encashment request, raised by
/// HR on the employee's behalf.
///
/// The same fields as `MyEncashmentRequestFormModal` (shared through
/// `EncashmentRequestFormFields`) plus a Company → Employee selection on top.
/// The employee's policy summary is loaded when one is picked, and the number
/// of days stays disabled until then. Updating can't change the employee, so
/// there it is shown read-only and the summary loads straight away through
/// [loadEncashableForEdit] (which must pass the request's id so the backend
/// doesn't count it against itself). The company isn't shown when updating: the
/// details response doesn't carry one and nothing here depends on it.
///
/// Creating only produces a Draft — submitting for approval is a separate
/// action on the details page.
class EmployeeEncashmentFormModal extends StatefulWidget {
  final int? defaultCompanyId;
  final MyEncashmentDetailModel? initialDetails;
  final Future<MyEncashableModel> Function()? loadEncashableForEdit;

  const EmployeeEncashmentFormModal.create({super.key, this.defaultCompanyId})
    : initialDetails = null,
      loadEncashableForEdit = null;

  const EmployeeEncashmentFormModal.edit({
    super.key,
    required MyEncashmentDetailModel this.initialDetails,
    required Future<MyEncashableModel> Function() this.loadEncashableForEdit,
  }) : defaultCompanyId = null;

  bool get isEdit => initialDetails != null;

  @override
  State<EmployeeEncashmentFormModal> createState() =>
      _EmployeeEncashmentFormModalState();
}

class _EmployeeEncashmentFormModalState
    extends State<EmployeeEncashmentFormModal> {
  final _daysController = TextEditingController();
  final _commentsController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  Timer? _employeeSearchDebounce;

  int? _companyId;
  String? _employeeId;

  MyEncashableModel? _encashable;
  bool _isLoading = false;
  String? _loadError;

  /// Validation is hidden until the user has typed or tried to submit, so an
  /// untouched empty field doesn't open on an error.
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    final details = widget.initialDetails;
    if (details != null) {
      _employeeId = details.employee.employeeId;
      _daysController.text = formatLeaveDays(details.numberOfDaysRequested);
      _commentsController.text = details.employeeComments ?? '';
      _isLoading = true;
      _load();
      return;
    }
    final provider = context.read<EmployeeEncashmentManagementProvider>();
    _companyId = widget.defaultCompanyId ?? provider.selectedCompanyId;
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _companyId;
      if (!mounted || companyId == null) return;
      provider.loadFormEmployees(companyId: companyId);
    });
  }

  @override
  void dispose() {
    _employeeSearchDebounce?.cancel();
    _daysController.dispose();
    _commentsController.dispose();
    _employeeSearchController.dispose();
    super.dispose();
  }

  void _onEmployeeSearchChanged() {
    final companyId = _companyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeEncashmentManagementProvider>().searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
    });
  }

  /// Loads the summary of the current employee; a response for an employee the
  /// user has since moved off is dropped.
  Future<void> _load() async {
    final employeeId = _employeeId;
    if (employeeId == null) return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final result = widget.isEdit
          ? await widget.loadEncashableForEdit!()
          : await context
                .read<EmployeeEncashmentManagementProvider>()
                .fetchEncashableForCreate(
                  employeeId: employeeId,
                  companyId: _companyId,
                );
      if (!mounted || employeeId != _employeeId) return;
      setState(() {
        _encashable = result;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted || employeeId != _employeeId) return;
      setState(() {
        _isLoading = false;
        _loadError = error.message ?? 'Failed to load encashment summary';
      });
    } catch (_) {
      if (!mounted || employeeId != _employeeId) return;
      setState(() {
        _isLoading = false;
        _loadError =
            'Network error. Please check your connection and try again.';
      });
    }
  }

  /// Drops everything that belonged to the previous employee.
  void _clearEmployeeScopedState() {
    _encashable = null;
    _loadError = null;
    _isLoading = false;
    _showErrors = false;
    _daysController.clear();
  }

  Future<void> _onCompanyChanged(int? companyId) async {
    if (companyId == _companyId) return;
    setState(() {
      _companyId = companyId;
      _employeeId = null;
      _clearEmployeeScopedState();
    });
    _employeeSearchController.clear();
    if (companyId != null) {
      await context
          .read<EmployeeEncashmentManagementProvider>()
          .loadFormEmployees(companyId: companyId);
    }
  }

  Future<void> _onEmployeeChanged(String? employeeId) async {
    if (employeeId == _employeeId) return;
    setState(() {
      _employeeId = employeeId;
      _clearEmployeeScopedState();
      _isLoading = employeeId != null;
    });
    _employeeSearchController.clear();
    if (employeeId != null) await _load();
  }

  void _submit(MyEncashableModel encashable) {
    setState(() => _showErrors = true);
    final employeeId = _employeeId;
    if (employeeId == null) {
      CustomToast.showToast('Select an employee', type: ToastType.warning);
      return;
    }
    final error = encashmentDaysError(_daysController.text, encashable);
    if (error != null) {
      CustomToast.showToast(error, type: ToastType.warning);
      return;
    }
    Navigator.pop(
      context,
      EmployeeEncashmentFormResult(
        employeeId: employeeId,
        numberOfDays: int.parse(_daysController.text.trim()),
        employeeComments: _commentsController.text.trim(),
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
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Update Employee Encashment Request'
                  : 'Create Employee Encashment Request',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _buildBody(context)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(BuildContext context) {
    final encashable = _encashable;
    return [
      if (widget.isEdit)
        LeaveFixedSummaryCard(
          employeeText: _employeeText(widget.initialDetails!),
          leaveType: encashable?.leaveType ?? 'Earned Leave',
        )
      else
        ..._employeeSelectors(context),
      const SizedBox(height: 16),
      if (_isLoading || _loadError != null)
        EncashmentSummaryLoadView(
          isLoading: _isLoading,
          error: _loadError,
          onRetry: _load,
        )
      else
        EncashmentRequestFormFields(
          encashable: encashable,
          daysController: _daysController,
          commentsController: _commentsController,
          isEdit: widget.isEdit,
          showErrors: _showErrors,
          onDaysChanged: (_) => setState(() => _showErrors = true),
          onCancel: () => Navigator.pop(context),
          onSubmit: () {
            if (encashable != null) _submit(encashable);
          },
        ),
    ];
  }

  String _employeeText(MyEncashmentDetailModel details) {
    final employee = details.employee;
    return employee.fullName.isEmpty
        ? employee.employeeId
        : '${employee.fullName} (${employee.employeeId})';
  }

  List<Widget> _employeeSelectors(BuildContext context) {
    final provider = context.watch<EmployeeEncashmentManagementProvider>();
    final companyId = _companyId;
    return [
      CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
        isRequired: true,
        items: provider.companies,
        displayText: (company) => company.name,
        idOf: (company) => company.id,
        selectedId: companyId,
        onChanged: (id) => _onCompanyChanged(id as int?),
      ),
      const SizedBox(height: 16),
      EntityFilterDropdown<EmployeeLeaveEmployeeOptionModel>(
        isRequired: true,
        label: 'Employee',
        icon: Icons.badge_outlined,
        defaultValue: 'Select Employee',
        enabled: companyId != null,
        items: provider.formEmployees,
        displayText: (employee) => employee.displayName,
        idOf: (employee) => employee.employeeId,
        selectedId: _employeeId,
        searchController: _employeeSearchController,
        isLoading: provider.formEmployeesLoading,
        hasMore: provider.formEmployeesHasMore,
        isLoadingMore: provider.formEmployeesLoadingMore,
        onLoadMore: companyId == null
            ? null
            : () => provider.loadMoreFormEmployees(companyId: companyId),
        onChanged: (id) => _onEmployeeChanged(id as String?),
      ),
    ];
  }
}
