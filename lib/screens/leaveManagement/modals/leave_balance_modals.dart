import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/leaveManagement/leave_balance_models.dart';
import '../../../providers/leaveManagementProviders/leave_balance_provider.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

String _numberText(double value) {
  if (value == value.truncateToDouble()) return value.toInt().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

num _numberPayload(double value) =>
    value == value.truncateToDouble() ? value.toInt() : value;

class LeaveBalanceCreateModal extends StatefulWidget {
  final int? defaultCompanyId;
  final List<int> years;

  const LeaveBalanceCreateModal({
    super.key,
    this.defaultCompanyId,
    required this.years,
  });

  @override
  State<LeaveBalanceCreateModal> createState() =>
      _LeaveBalanceCreateModalState();
}

class _LeaveBalanceCreateModalState extends State<LeaveBalanceCreateModal> {
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _policySearchController = TextEditingController();
  final _usedDaysController = TextEditingController(text: '0');
  final _carryForwardController = TextEditingController(text: '0');
  Timer? _policySearchDebounce;

  int? _companyId;
  String? _employeeId;
  int? _leavePolicyId;
  int? _year;

  @override
  void initState() {
    super.initState();
    final provider = context.read<LeaveBalanceProvider>();
    _companyId = widget.defaultCompanyId ?? provider.companies.firstOrNull?.id;
    _year = DateTime.now().year;
    if (!widget.years.contains(_year)) _year = widget.years.firstOrNull;
    _policySearchController.addListener(_onPolicySearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialOptions());
  }

  Future<void> _loadInitialOptions() async {
    if (!mounted) return;
    final provider = context.read<LeaveBalanceProvider>();
    provider.resetFormOptions();
    final companyId = _companyId;
    if (companyId != null) {
      await provider.loadFormOptions(companyId: companyId);
    }
  }

  void _onPolicySearchChanged() {
    final companyId = _companyId;
    if (companyId == null) return;
    _policySearchDebounce?.cancel();
    _policySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<LeaveBalanceProvider>().searchFormPolicies(
        companyId: companyId,
        query: _policySearchController.text,
      );
    });
  }

  Future<void> _onCompanyChanged(int? companyId) async {
    if (companyId == _companyId) return;
    setState(() {
      _companyId = companyId;
      _employeeId = null;
      _leavePolicyId = null;
      _employeeSearchController.clear();
      _policySearchController.clear();
    });
    final provider = context.read<LeaveBalanceProvider>();
    provider.resetFormOptions();
    if (companyId != null) {
      await provider.loadFormOptions(companyId: companyId);
    }
  }

  @override
  void dispose() {
    _policySearchDebounce?.cancel();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _policySearchController.dispose();
    _usedDaysController.dispose();
    _carryForwardController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_companyId == null) return _warning('Select a company');
    if (_employeeId == null) return _warning('Select an employee');
    if (_leavePolicyId == null) return _warning('Select a leave policy');
    if (_year == null) return _warning('Select a year');
    final usedDays = double.tryParse(_usedDaysController.text.trim());
    final carryForward = double.tryParse(_carryForwardController.text.trim());
    if (usedDays == null || usedDays < 0) {
      return _warning('Total used days must be zero or greater');
    }
    if (carryForward == null || carryForward < 0) {
      return _warning('Carry forward balance must be zero or greater');
    }
    Navigator.pop(context, <String, dynamic>{
      'employee': _employeeId,
      'leave_policy': _leavePolicyId,
      'year': _year,
      'total_used_days': _numberPayload(usedDays),
      'carry_forward_balance': _numberPayload(carryForward),
    });
  }

  void _warning(String message) {
    CustomToast.showToast(message, type: ToastType.warning);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeaveBalanceProvider>();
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
              icon: Icons.account_balance_wallet_outlined,
              title: 'Create Leave Balance',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<LeaveBalanceCompanyModel>(
                    isRequired: true,
                    items: provider.companies,
                    displayText: (company) => company.name,
                    idOf: (company) => company.id,
                    selectedId: _companyId,
                    searchController: _companySearchController,
                    onChanged: (value) => _onCompanyChanged(value as int?),
                  ),
                  const SizedBox(height: 16),
                  EntityFilterDropdown<LeaveBalanceEmployeeOptionModel>(
                    isRequired: true,
                    label: 'Employee',
                    icon: Icons.badge_outlined,
                    defaultValue: 'Select Employee',
                    enabled: _companyId != null,
                    isLoading: provider.formOptionsLoading,
                    items: provider.formEmployees,
                    displayText: (employee) => employee.displayName,
                    idOf: (employee) => employee.employeeId,
                    selectedId: _employeeId,
                    searchController: _employeeSearchController,
                    hasMore: provider.formEmployeesHasMore,
                    isLoadingMore: provider.formEmployeesLoadingMore,
                    onLoadMore: _companyId == null
                        ? null
                        : () => provider.loadMoreFormEmployees(
                            companyId: _companyId!,
                          ),
                    onChanged: (value) {
                      setState(() => _employeeId = value as String?);
                      _employeeSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),
                  EntityFilterDropdown<LeaveBalancePolicyOptionModel>(
                    isRequired: true,
                    label: 'Leave Policy',
                    icon: Icons.event_note_outlined,
                    defaultValue: 'Select Leave Policy',
                    enabled: _companyId != null,
                    isLoading: provider.formOptionsLoading,
                    items: provider.formPolicies,
                    displayText: (policy) => policy.leaveType,
                    idOf: (policy) => policy.id,
                    selectedId: _leavePolicyId,
                    searchController: _policySearchController,
                    hasMore: provider.formPoliciesHasMore,
                    isLoadingMore: provider.formPoliciesLoadingMore,
                    onLoadMore: _companyId == null
                        ? null
                        : () => provider.loadMoreFormPolicies(
                            companyId: _companyId!,
                          ),
                    onChanged: (value) {
                      setState(() => _leavePolicyId = value as int?);
                      _policySearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),
                  EntityFilterDropdown<int>(
                    isRequired: true,
                    label: 'Year',
                    icon: Icons.calendar_today_outlined,
                    defaultValue: 'Select Year',
                    items: widget.years,
                    displayText: (year) => year.toString(),
                    idOf: (year) => year,
                    selectedId: _year,
                    onChanged: (value) => setState(() => _year = value as int?),
                  ),
                  const SizedBox(height: 16),
                  _balanceFields(),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create Leave Balance'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _balanceFields() {
    final fields = [
      CustomTextFormField(
        isRequired: true,
        controller: _usedDaysController,
        label: 'Total Used Days',
        hint: '0',
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
      ),
      CustomTextFormField(
        isRequired: true,
        controller: _carryForwardController,
        label: 'Carry Forward Balance',
        hint: '0',
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 520) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: fields[0]),
              const SizedBox(width: 16),
              Expanded(child: fields[1]),
            ],
          );
        }
        return Column(
          children: [fields[0], const SizedBox(height: 16), fields[1]],
        );
      },
    );
  }
}

class LeaveBalanceUpdateModal extends StatefulWidget {
  final LeaveBalanceDetailModel details;

  const LeaveBalanceUpdateModal({super.key, required this.details});

  @override
  State<LeaveBalanceUpdateModal> createState() =>
      _LeaveBalanceUpdateModalState();
}

class _LeaveBalanceUpdateModalState extends State<LeaveBalanceUpdateModal> {
  late final TextEditingController _usedDaysController;
  late final TextEditingController _carryForwardController;

  @override
  void initState() {
    super.initState();
    _usedDaysController = TextEditingController(
      text: _numberText(widget.details.totalUsedDays),
    );
    _carryForwardController = TextEditingController(
      text: _numberText(widget.details.carryForwardBalance),
    );
  }

  @override
  void dispose() {
    _usedDaysController.dispose();
    _carryForwardController.dispose();
    super.dispose();
  }

  void _submit() {
    final usedDays = double.tryParse(_usedDaysController.text.trim());
    final carryForward = double.tryParse(_carryForwardController.text.trim());
    if (usedDays == null || usedDays < 0) {
      return _warning('Total used days must be zero or greater');
    }
    if (carryForward == null || carryForward < 0) {
      return _warning('Carry forward balance must be zero or greater');
    }
    Navigator.pop(context, <String, dynamic>{
      'total_used_days': _numberPayload(usedDays),
      'carry_forward_balance': _numberPayload(carryForward),
    });
  }

  void _warning(String message) {
    CustomToast.showToast(message, type: ToastType.warning);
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
              icon: Icons.edit_note_rounded,
              title: 'Update Leave Balance',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    color: Colors.blueGrey.withAlpha(40),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 5,
                        children: [
                          Text(
                            widget.details.employee.fullName,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${widget.details.employee.employeeId} · '
                            '${widget.details.leavePolicy.leaveType} · '
                            '${widget.details.year}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(
                            'Employee, leave policy, and year cannot be changed.',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    isRequired: true,
                    controller: _usedDaysController,
                    label: 'Total Used Days',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      InputFormatting.toDecimalPlaces(decimalPlaces: 2),
                    ],
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    isRequired: true,
                    controller: _carryForwardController,
                    label: 'Carry Forward Balance',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      InputFormatting.toDecimalPlaces(decimalPlaces: 2),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Update Leave Balance'),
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

class BulkCarryForwardDialog extends StatefulWidget {
  final List<LeaveBalanceCompanyModel> companies;
  final int? defaultCompanyId;
  final int? defaultSourceYear;
  final List<int> sourceYears;
  final Future<bool> Function(int companyId, int sourceYear) onSubmit;

  const BulkCarryForwardDialog({
    super.key,
    required this.companies,
    this.defaultCompanyId,
    this.defaultSourceYear,
    required this.sourceYears,
    required this.onSubmit,
  });

  @override
  State<BulkCarryForwardDialog> createState() => _BulkCarryForwardDialogState();
}

class _BulkCarryForwardDialogState extends State<BulkCarryForwardDialog> {
  final _companySearchController = TextEditingController();
  int? _companyId;
  int? _targetYear;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _companyId = widget.defaultCompanyId ?? widget.companies.firstOrNull?.id;
    _targetYear = widget.defaultSourceYear ?? DateTime.now().year;
  }

  @override
  void dispose() {
    _companySearchController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final companyId = _companyId;
    final targetYear = _targetYear;
    if (companyId == null) return _warning('Select a company');
    if (targetYear == null) return _warning('Select a target year');
    setState(() => _isSubmitting = true);
    final success = await widget.onSubmit(companyId, targetYear - 1);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (success) Navigator.pop(context);
  }

  void _warning(String message) {
    CustomToast.showToast(message, type: ToastType.warning);
  }

  @override
  Widget build(BuildContext context) {
    final targetYears =
        widget.sourceYears.map((sourceYear) => sourceYear + 1).toSet().toList()
          ..sort();
    return PopScope(
      canPop: !_isSubmitting,
      child: AlertDialog(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Bulk Carry Forward Leave Balances',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: _isSubmitting ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(
                  color: Colors.amber.withAlpha(28),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_rounded,
                      color: Colors.amber,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This will calculate and apply unused leave balances '
                        'from the year before the target year for all eligible '
                        'employees in the company. Each leave type carries its '
                        'Carry Forward (%) of the unused days (available less '
                        'pending), rounded to the nearest whole day.',
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: Colors.amber.shade800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              CompanyFilterDropdown<LeaveBalanceCompanyModel>(
                isRequired: true,
                enabled: !_isSubmitting,
                items: widget.companies,
                displayText: (company) => company.name,
                idOf: (company) => company.id,
                selectedId: _companyId,
                searchController: _companySearchController,
                onChanged: (value) =>
                    setState(() => _companyId = value as int?),
              ),
              const SizedBox(height: 16),
              EntityFilterDropdown<int>(
                isRequired: true,
                label: 'Target Year',
                icon: Icons.calendar_today_outlined,
                defaultValue: 'Select Target Year',
                enabled: !_isSubmitting,
                items: targetYears,
                displayText: (year) => year.toString(),
                idOf: (year) => year,
                selectedId: _targetYear,
                onChanged: (value) =>
                    setState(() => _targetYear = value as int?),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: _isSubmitting ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepOrange,
              foregroundColor: Colors.white,
            ),
            icon: _isSubmitting
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.forward_rounded),
            label: Text(
              _isSubmitting ? 'Processing...' : 'Execute Carry Forward',
            ),
          ),
        ],
      ),
    );
  }
}