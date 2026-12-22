import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/employee/add_employee_models.dart'
    show EmployeeSalaryStructureOption;
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_salary_structure_models.dart';
import '../../../providers/employeeProviders/employee_salary_structure_form_provider.dart';
import '../../../repositories/employeeRepositories/employee_salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salary/utils/salary_type_utils.dart';

/// Assign / edit form for an employee's salary structure. It validates locally
/// and pops the request payload; the caller sends it
/// (`EmployeeSalaryStructuresProvider.createAssignment` /
/// `EmployeeSalaryStructureDetailsProvider.updateAssignment`).
///
/// The employee and the salary structure are picked from the company's paged,
/// server-searched lists, which live in a provider owned by this form
/// ([EmployeeSalaryStructureFormProvider]) so it works the same from the list and
/// from the details page. Assigning starts on the company the list is open on
/// and lets the user pick another: both lists are scoped to the company, so a
/// change drops the picks and loads them again. Editing has no company field
/// (the employee is fixed, and with them the company).
///
/// Edit ([initial]) fixes the employee and shows them as a card. The structure
/// is only sent when it was changed — the backend refuses an inactive one, which
/// would otherwise block editing the dates of an assignment whose structure has
/// since been switched off.
class EmployeeSalaryStructureFormModal extends StatelessWidget {
  final int companyId;

  /// The companies the user may assign in; only read when assigning.
  final List<EmployeeCompanyOption> companies;
  final EmployeeSalaryStructureDetailModel? initial;

  const EmployeeSalaryStructureFormModal({
    super.key,
    required this.companyId,
    this.companies = const [],
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => EmployeeSalaryStructureFormProvider(
        repository: context.read<EmployeeSalaryStructureRepository>(),
        companyId: companyId,
        employeeFixed: initial != null,
      ),
      child: _EmployeeSalaryStructureForm(
        companies: companies,
        initial: initial,
      ),
    );
  }
}

class _EmployeeSalaryStructureForm extends StatefulWidget {
  final List<EmployeeCompanyOption> companies;
  final EmployeeSalaryStructureDetailModel? initial;

  const _EmployeeSalaryStructureForm({
    required this.companies,
    required this.initial,
  });

  @override
  State<_EmployeeSalaryStructureForm> createState() =>
      _EmployeeSalaryStructureFormState();
}

class _EmployeeSalaryStructureFormState
    extends State<_EmployeeSalaryStructureForm> {
  final _customBaseController = TextEditingController();
  final _customHourlyController = TextEditingController();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _structureSearchController = TextEditingController();

  Timer? _employeeDebounce;
  Timer? _structureDebounce;

  String? _employeeId;
  int? _structureId;
  DateTime? _effectiveFrom;
  DateTime? _effectiveTo;
  bool _isActive = true;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controllers.
    _employeeSearchController.addListener(
      () => _debounced(
        _employeeSearchController,
        (t) => _employeeDebounce = t,
        _employeeDebounce,
        (p, q) => p.searchEmployees(q),
      ),
    );
    _structureSearchController.addListener(
      () => _debounced(
        _structureSearchController,
        (t) => _structureDebounce = t,
        _structureDebounce,
        (p, q) => p.searchStructures(q),
      ),
    );

    final record = widget.initial;
    if (record != null) {
      _employeeId = record.employeeId;
      _structureId = record.structureId;
      _effectiveFrom = record.effectiveFrom;
      _effectiveTo = record.effectiveTo;
      _isActive = record.isActive;
      final base = record.customBaseSalary;
      if (base != null && base > 0) {
        _customBaseController.text = salaryTypeAmountText(base);
      }
      final hourly = record.customHourlyRate;
      if (hourly != null && hourly > 0) {
        _customHourlyController.text = salaryTypeAmountText(hourly);
      }
      _remarksController.text = record.remarks;
    } else {
      _effectiveFrom = employeeToday();
    }
    _showDate(_fromController, _effectiveFrom);
    _showDate(_toController, _effectiveTo);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<EmployeeSalaryStructureFormProvider>().load();
    });
  }

  static void _showDate(TextEditingController controller, DateTime? date) {
    controller.text = date == null ? '' : employeeApiDate(date);
  }

  void _debounced(
    TextEditingController controller,
    void Function(Timer) store,
    Timer? previous,
    Future<void> Function(EmployeeSalaryStructureFormProvider, String) search,
  ) {
    previous?.cancel();
    store(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(
          context.read<EmployeeSalaryStructureFormProvider>(),
          controller.text,
        );
      }),
    );
  }

  @override
  void dispose() {
    _customBaseController.dispose();
    _customHourlyController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _structureSearchController.dispose();
    _employeeDebounce?.cancel();
    _structureDebounce?.cancel();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? current, {DateTime? first}) {
    return showAppDatePicker(
      context: context,
      initialDate: current ?? first ?? DateTime.now(),
      firstDate: first ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> _pickFrom() async {
    final picked = await _pick(_effectiveFrom);
    if (picked == null) return;
    setState(() {
      _effectiveFrom = picked;
      _showDate(_fromController, picked);
    });
  }

  Future<void> _pickTo() async {
    final picked = await _pick(_effectiveTo, first: _effectiveFrom);
    if (picked == null) return;
    setState(() {
      _effectiveTo = picked;
      _showDate(_toController, picked);
    });
  }

  void _clearTo() => setState(() {
    _effectiveTo = null;
    _toController.clear();
  });

  /// A new company has its own employees and structures, so the picks (and
  /// anything typed into their search boxes) are dropped and the lists reload.
  void _onCompanyChanged(Object? id) {
    final companyId = id as int?;
    final provider = context.read<EmployeeSalaryStructureFormProvider>();
    if (companyId == null || companyId == provider.companyId) return;
    setState(() {
      _employeeId = null;
      _structureId = null;
    });
    _companySearchController.clear();
    _employeeSearchController.clear();
    _structureSearchController.clear();
    // Clearing the boxes schedules a search of the lists; selectCompany already
    // reloads them, so that search would only repeat the request.
    _employeeDebounce?.cancel();
    _structureDebounce?.cancel();
    provider.selectCompany(companyId);
  }

  // ── Option lists (with the current pick kept resolvable) ──────────────────

  /// The structure options plus the assignment's own structure when the loaded
  /// page doesn't hold it (it may be inactive now, and the list only has active
  /// ones).
  List<EmployeeSalaryStructureOption> _structureItems(
    List<EmployeeSalaryStructureOption> loaded,
  ) {
    final own = widget.initial?.structure;
    if (own == null || loaded.any((s) => s.id == own.id)) return loaded;
    return [
      EmployeeSalaryStructureOption(
        id: own.id,
        name: own.structureName,
        baseSalaryText: own.baseSalary?.toStringAsFixed(2),
        hourlyRateText: own.hourlyRate?.toStringAsFixed(2),
      ),
      ...loaded,
    ];
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  /// The typed amount, or null when the field is empty. NaN for text that is
  /// not a number.
  static double? _amountOf(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text) ?? double.nan;
  }

  void _submit() {
    final base = _amountOf(_customBaseController);
    final hourly = _amountOf(_customHourlyController);
    final from = _effectiveFrom;
    final to = _effectiveTo;

    String? problem;
    if (!_isEdit && _employeeId == null) {
      problem = 'Please select an employee';
    } else if (_structureId == null) {
      problem = 'Please select a salary structure';
    } else if (from == null) {
      problem = 'Please select an effective from date';
    } else if (to != null && to.isBefore(from)) {
      problem = 'Effective to date must be on or after the effective from date';
    } else if ((base?.isNaN ?? false) || (hourly?.isNaN ?? false)) {
      problem = 'Please enter a valid custom amount';
    } else if ((base ?? 0) > 0 && (hourly ?? 0) > 0) {
      // The backend refuses both, so the form does before the round trip.
      problem =
          'Choose either a custom base salary or a custom hourly rate, not both';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    final initial = widget.initial;
    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'employee': _employeeId,
      if (!_isEdit || _structureId != initial!.structureId)
        'salary_structure': _structureId,
      'effective_from': employeeApiDate(from!),
      'effective_to': to == null ? null : employeeApiDate(to),
      'custom_base_salary': base == null ? null : salaryTypeAmountText(base),
      'custom_hourly_rate': hourly == null
          ? null
          : salaryTypeAmountText(hourly),
      'is_active': _isActive,
      'remarks': _remarksController.text.trim(),
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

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
                  ? 'Edit Salary Structure'
                  : 'Assign Salary Structure',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<EmployeeSalaryStructureFormProvider>();
    final textTheme = Theme.of(context).textTheme;
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final structures = _structureItems(provider.structures);
    final employee = widget.initial?.employee;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (!_isEdit) ...[
            CompanyFilterDropdown<EmployeeCompanyOption>(
              isRequired: true,
              items: widget.companies,
              displayText: (c) => c.name,
              idOf: (c) => c.id,
              selectedId: provider.companyId,
              searchController: _companySearchController,
              filterLocally: true,
              onChanged: _onCompanyChanged,
            ),
            const SizedBox(height: 16),
          ],

          if (_isEdit)
            InfoCardDetailed(
              icon: Icons.person_outline_rounded,
              color: AppTheme.primaryColor,
              title: widget.initial!.employeeName,
              subtitle: widget.initial!.employeeId,
              rows: [
                InfoRow(
                  icon: Icons.account_tree_outlined,
                  label: 'Department',
                  value: employee?.department ?? '—',
                ),
                InfoRow(
                  icon: Icons.badge_outlined,
                  label: 'Designation',
                  value: employee?.designation ?? '—',
                ),
              ],
            )
          else
            EntityFilterDropdown<EmployeeSalaryStructureEmployeeOption>(
              isRequired: true,
              label: 'Employee',
              icon: Icons.person_outline_rounded,
              defaultValue: 'Select Employee',
              items: provider.employees,
              displayText: (e) => e.label,
              idOf: (e) => e.employeeId,
              selectedId: _employeeId,
              searchController: _employeeSearchController,
              isLoading: loading,
              hasMore: provider.employeesHasMore,
              isLoadingMore: provider.employeesLoadingMore,
              onLoadMore: provider.loadMoreEmployees,
              onChanged: (id) {
                setState(() => _employeeId = id as String?);
                _employeeSearchController.clear();
              },
            ),
          const SizedBox(height: 16),

          EntityFilterDropdown<EmployeeSalaryStructureOption>(
            isRequired: true,
            label: 'Salary Structure',
            icon: Icons.account_balance_wallet_outlined,
            defaultValue: 'Select Salary Structure',
            items: structures,
            displayText: (s) => s.label,
            idOf: (s) => s.id,
            selectedId: _structureId,
            searchController: _structureSearchController,
            isLoading: loading,
            hasMore: provider.structuresHasMore,
            isLoadingMore: provider.structuresLoadingMore,
            onLoadMore: provider.loadMoreStructures,
            onChanged: (id) {
              setState(() => _structureId = id as int?);
              _structureSearchController.clear();
            },
          ),
          if (provider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                provider.error!,
                style: textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _customBaseController,
            label: 'Custom Base Salary (৳)',
            hint: 'Leave blank to use the structure default',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _customHourlyController,
            label: 'Custom Hourly Rate (৳)',
            hint: 'Leave blank to use the structure default',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _fromController,
            label: 'Effective From',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickFrom,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _toController,
            label: 'Effective To',
            hint: 'Open ended',
            isReadOnly: true,
            suffixIcon: _effectiveTo == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    tooltip: 'Clear effective to',
                    onPressed: _clearTo,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
            onTap: _pickTo,
          ),
          const SizedBox(height: 8),

          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
            title: Text(salaryTypeStatusLabel(_isActive)),
            subtitle: const Text(
              'An active assignment is the structure the employee is paid on.',
            ),
          ),
          const SizedBox(height: 8),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Optional notes or promotion / transfer justification',
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              _isEdit ? Icons.check_circle_outline_rounded : Icons.save_rounded,
            ),
            label: Text(_isEdit ? 'Update Structure' : 'Assign Structure'),
          ),
        ],
      ),
    );
  }
}
