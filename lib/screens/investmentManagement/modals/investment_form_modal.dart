import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/investmentManagement/investment_models.dart';
import '../../../providers/investmentManagementProviders/investment_employee_source.dart';
import '../../../services/download_manager.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../leaveManagement/utils/employee_leave_document_tile.dart';
import '../utils/investment_widgets.dart';

const investmentDocumentExtensions = [
  'pdf',
  'doc',
  'docx',
  'jpg',
  'jpeg',
  'png',
];
const investmentDocumentMaxBytes = 10 * 1024 * 1024;

/// The largest amount the backend accepts (`max 99999999.99`).
const investmentMaxAmount = 99999999.99;

/// Lets the user pick one supporting document and returns it when it is within
/// the size limit; an oversized file is rejected with a warning toast.
Future<PlatformFile?> pickInvestmentDocument() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: investmentDocumentExtensions,
  );
  if (file == null) return null;
  final size = await file.length();
  if (size == null) {
    CustomToast.showToast('Failed to get file size', type: ToastType.error);
    return null;
  }
  if (size > investmentDocumentMaxBytes) {
    CustomToast.showToast(
      '${file.name} exceeds the 10MB limit and was not added',
      type: ToastType.warning,
    );
    return null;
  }
  return file;
}

String _formatFileSize(int? bytes) {
  if (bytes == null) return 'Error reading size';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Create / edit form for an investment declaration, shared by My Investment
/// Requests and Employee Investment Management.
///
/// Creating takes a fiscal year, an investment type, the amount, the investment
/// date, an optional maturity date, description and document — and, when handed
/// an [employeeSource], first a company (it only scopes the lookup, it is never
/// submitted) and one of its employees. It only produces a Draft; submitting for
/// approval is a separate action on the details page. Editing changes the same
/// fields, so only the employee is shown read-only. The form validates locally and
/// pops an [InvestmentFormData]; the caller does the API call.
class InvestmentFormModal extends StatefulWidget {
  final Map<String, String> investmentTypes;
  final InvestmentEmployeeSource? employeeSource;
  final int? defaultCompanyId;
  final InvestmentDetailModel? initialDetails;

  /// Edit mode only: whether to say whose declaration it is (the HR feature; a
  /// self-service declaration is always the signed-in employee's own).
  final bool showEmployee;

  /// [investmentTypes] feeds the type dropdown; pass an [employeeSource] to add
  /// the Company and Employee fields.
  const InvestmentFormModal.create({
    super.key,
    required this.investmentTypes,
    this.employeeSource,
    this.defaultCompanyId,
  }) : initialDetails = null,
       showEmployee = false;

  const InvestmentFormModal.edit({
    super.key,
    required this.investmentTypes,
    required InvestmentDetailModel this.initialDetails,
    this.showEmployee = false,
  }) : employeeSource = null,
       defaultCompanyId = null;

  bool get isEdit => initialDetails != null;

  @override
  State<InvestmentFormModal> createState() => _InvestmentFormModalState();
}

class _InvestmentFormModalState extends State<InvestmentFormModal> {
  final _amountController = TextEditingController();
  final _investmentDateController = TextEditingController();
  final _maturityDateController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  // The type dropdown is searchable; its controller lives in this State so the
  // pick is remembered (see the EntityFilterDropdown gotcha).
  final _typeSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  String? _selectedFiscalYear;
  String? _selectedType;
  DateTime? _investmentDate;
  DateTime? _maturityDate;
  PlatformFile? _newDocument;
  bool _openingExisting = false;
  bool _openingNew = false;

  @override
  void initState() {
    super.initState();
    final details = widget.initialDetails;
    if (details != null) {
      _selectedFiscalYear = details.fiscalYear.isEmpty
          ? null
          : details.fiscalYear;
      _selectedType = details.investmentType;
      _amountController.text = details.amount.toStringAsFixed(2);
      _investmentDate = details.investmentDate;
      _maturityDate = details.maturityDate;
      _descriptionController.text = details.description ?? '';
    } else {
      final now = DateTime.now();
      _selectedFiscalYear = now.year.toString();
      // Declarations are usually made the day they happen; the user can change it.
      _investmentDate = DateTime(now.year, now.month, now.day);
      _selectedCompanyId = widget.defaultCompanyId;
      // SearchableDropdown's search box has no onChanged of its own, so the
      // server-side employee search is driven by listening on the controller.
      _employeeSearchController.addListener(_onEmployeeSearchChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final companyId = _selectedCompanyId;
        final source = widget.employeeSource;
        if (!mounted || source == null || companyId == null) return;
        source.loadFormEmployees(companyId: companyId);
      });
    }
    _investmentDateController.text = _display(_investmentDate);
    _maturityDateController.text = _display(_maturityDate);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _investmentDateController.dispose();
    _maturityDateController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _typeSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    super.dispose();
  }

  String _display(DateTime? date) =>
      date == null ? '' : formatInvestmentDate(date);

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    final source = widget.employeeSource;
    if (source == null || companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      source.searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
    });
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
    });
    _employeeSearchDebounce?.cancel();
    _employeeSearchController.clear();
    final source = widget.employeeSource;
    if (source == null) return;
    if (id == null) {
      source.clearFormEmployees();
    } else {
      await source.loadFormEmployees(companyId: id);
    }
  }

  Future<void> _pickInvestmentDate() async {
    final today = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _investmentDate ?? today,
      firstDate: DateTime(2000),
      // An investment can't be dated in the future.
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (picked == null) return;
    setState(() {
      _investmentDate = picked;
      _investmentDateController.text = _display(picked);
      // A maturity date has to stay after the investment date.
      final maturity = _maturityDate;
      if (maturity != null && !maturity.isAfter(picked)) {
        _maturityDate = null;
        _maturityDateController.clear();
      }
    });
  }

  Future<void> _pickMaturityDate() async {
    final investment = _investmentDate;
    if (investment == null) return;
    final earliest = investment.add(const Duration(days: 1));
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _maturityDate ?? earliest,
      firstDate: earliest,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _maturityDate = picked;
      _maturityDateController.text = _display(picked);
    });
  }

  Future<void> _pickDocument() async {
    final file = await pickInvestmentDocument();
    if (file == null || !mounted) return;
    setState(() => _newDocument = file);
  }

  Future<void> _openExistingDocument() async {
    final details = widget.initialDetails;
    final url = details?.documentUrl;
    if (url == null) return;
    setState(() => _openingExisting = true);
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: url,
        fileName: details?.documentFileName ?? 'investment_document',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        CustomToast.showToast('Requested Document not found in server', type: ToastType.error);
      }
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingExisting = false);
    }
  }

  Future<void> _openNewDocument() async {
    final file = _newDocument;
    if (file == null) return;
    setState(() => _openingNew = true);
    try {
      await context.read<DownloadManager>().openLocalFile(
        fileName: file.name,
        filePath: file.path,
        bytes: await file.readAsBytes(),
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingNew = false);
    }
  }

  void _warning(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    if (!widget.isEdit &&
        widget.employeeSource != null &&
        _selectedEmployeeId == null) {
      return _warning(
        _selectedCompanyId == null
            ? 'Please select a company and an employee'
            : 'Please select an employee',
      );
    }
    final fiscalYear = _selectedFiscalYear;
    if (fiscalYear == null) return _warning('Please select a fiscal year');
    final type = _selectedType;
    if (type == null || type.isEmpty) {
      return _warning('Please select an investment type');
    }

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      return _warning('Please enter an investment amount greater than 0');
    }
    if (amount > investmentMaxAmount) {
      return _warning('The investment amount cannot exceed 99,999,999.99');
    }

    final investmentDate = _investmentDate;
    if (investmentDate == null) {
      return _warning('Please select the investment date');
    }
    // The backend only accepts a date in the fiscal year or the one after it.
    final year = int.tryParse(fiscalYear);
    if (year != null &&
        investmentDate.year != year &&
        investmentDate.year != year + 1) {
      return _warning('The investment date must fall in $year or ${year + 1}');
    }
    final maturity = _maturityDate;
    if (maturity != null && !maturity.isAfter(investmentDate)) {
      return _warning('The maturity date must be after the investment date');
    }

    Navigator.pop(
      context,
      InvestmentFormData(
        employeeId: widget.isEdit ? null : _selectedEmployeeId,
        fiscalYear: fiscalYear,
        investmentType: type,
        amount: amount,
        investmentDate: investmentDate,
        maturityDate: maturity,
        description: _descriptionController.text.trim(),
        document: _newDocument,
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
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Investment Declaration'
                  : 'Declare Investment',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (widget.isEdit)
                    _fixedSummary(widget.initialDetails!)
                  else if (widget.employeeSource != null)
                    ListenableBuilder(
                      listenable: widget.employeeSource!,
                      builder: (context, _) => Column(children: _scopeFields()),
                    ),
                  ..._detailFields(),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit ? Icons.save_rounded : Icons.send_rounded,
                    ),
                    label: Text(
                      widget.isEdit ? 'Save Changes' : 'Create Declaration',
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

  /// Company → Employee (scoped on the company).
  List<Widget> _scopeFields() {
    final source = widget.employeeSource!;
    return [
      CompanyFilterDropdown<InvestmentCompanyModel>(
        isRequired: true,
        items: source.companies,
        displayText: (company) => company.name,
        idOf: (company) => company.id,
        selectedId: _selectedCompanyId,
        searchController: _companySearchController,
        filterLocally: true,
        onChanged: (id) => _onCompanyChanged(id as int?),
      ),
      const SizedBox(height: 16),
      EntityFilterDropdown<InvestmentEmployeeOptionModel>(
        isRequired: true,
        label: 'Employee',
        icon: Icons.badge_outlined,
        defaultValue: 'Select Employee',
        enabled: _selectedCompanyId != null,
        disabledHint: 'Select a company first',
        items: source.formEmployees,
        displayText: (employee) => employee.displayName,
        idOf: (employee) => employee.employeeId,
        selectedId: _selectedEmployeeId,
        searchController: _employeeSearchController,
        isLoading: source.formEmployeesLoading,
        hasMore: source.formEmployeesHasMore,
        isLoadingMore: source.formEmployeesLoadingMore,
        onLoadMore: _selectedCompanyId == null
            ? null
            : () =>
                  source.loadMoreFormEmployees(companyId: _selectedCompanyId!),
        onChanged: (id) {
          setState(() => _selectedEmployeeId = id as String?);
          _employeeSearchController.clear();
        },
      ),
      const SizedBox(height: 16),
    ];
  }

  List<Widget> _detailFields() {
    final selectedYear = _selectedFiscalYear;
    final fiscalYears = {
      ...investmentFiscalYearOptions(),
      // An existing declaration may sit outside the offered range.
      if (selectedYear != null) selectedYear,
    }.toList()..sort();
    final types = widget.investmentTypes.entries.toList();
    final currentType = _selectedType;
    if (currentType != null &&
        currentType.isNotEmpty &&
        !widget.investmentTypes.containsKey(currentType)) {
      // Keep an existing declaration's type selectable if the utils lack it.
      types.add(
        MapEntry(currentType, widget.initialDetails?.typeLabel ?? currentType),
      );
    }
    final textTheme = Theme.of(context).textTheme;

    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final yearField = EntityFilterDropdown<String>(
            isRequired: true,
            label: 'Fiscal Year',
            icon: Icons.event_note_rounded,
            defaultValue: 'Select Fiscal Year',
            items: fiscalYears,
            displayText: (year) => year,
            idOf: (year) => year,
            selectedId: _selectedFiscalYear,
            onChanged: (id) =>
                setState(() => _selectedFiscalYear = id as String?),
          );
          final typeField = EntityFilterDropdown<MapEntry<String, String>>(
            isRequired: true,
            label: 'Investment Type',
            icon: Icons.trending_up_rounded,
            defaultValue: 'Select Investment Type',
            items: types,
            displayText: (entry) => entry.value,
            idOf: (entry) => entry.key,
            selectedId: _selectedType,
            filterLocally: true,
            searchController: _typeSearchController,
            onChanged: (id) => setState(() => _selectedType = id as String?),
          );
          if (constraints.maxWidth > 500) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: yearField),
                const SizedBox(width: 16),
                Expanded(child: typeField),
              ],
            );
          }
          return Column(
            children: [yearField, const SizedBox(height: 16), typeField],
          );
        },
      ),
      const SizedBox(height: 16),
      CustomTextFormField(
        isRequired: true,
        controller: _amountController,
        label: 'Investment Amount',
        hint: 'e.g. 150000.00',
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
      ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, constraints) {
          final investmentField = CustomTextFormField(
            isRequired: true,
            controller: _investmentDateController,
            label: 'Investment Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickInvestmentDate,
          );
          final maturityField = CustomTextFormField(
            controller: _maturityDateController,
            label: 'Maturity Date',
            hint: _investmentDate == null
                ? 'Select the investment date first'
                : 'Optional',
            enabled: _investmentDate != null,
            isReadOnly: true,
            suffix: _maturityDate == null
                ? null
                : IconButton(
                    tooltip: 'Clear maturity date',
                    onPressed: () => setState(() {
                      _maturityDate = null;
                      _maturityDateController.clear();
                    }),
                    icon: const Icon(Icons.close_rounded),
                  ),
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickMaturityDate,
          );
          if (constraints.maxWidth > 500) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: investmentField),
                const SizedBox(width: 16),
                Expanded(child: maturityField),
              ],
            );
          }
          return Column(
            children: [
              investmentField,
              const SizedBox(height: 16),
              maturityField,
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _descriptionController,
        label: 'Description',
        hint: 'Optional details about this investment',
        minLines: 3,
        maxLines: 7,
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text('Supporting Document', style: textTheme.labelLarge),
          ),
          Text('PDF, DOC, JPG, PNG (Max 10MB)', style: textTheme.labelMedium),
        ],
      ),
      const SizedBox(height: 8),
      ..._documentSection(textTheme),
    ];
  }

  List<Widget> _documentSection(TextTheme textTheme) {
    final details = widget.initialDetails;
    final existingUrl = details?.documentUrl;
    final newDocument = _newDocument;
    final replacing = newDocument != null && existingUrl != null;
    return [
      if (existingUrl != null)
        EmployeeLeaveDocumentTile(
          fileName: details?.documentFileName ?? 'Investment document',
          extension: employeeLeaveFileExtension(
            details?.documentFileName ?? '',
          ),
          networkImageUrl: existingUrl,
          trailingBadge: GenericChip(
            label: replacing ? 'Will be replaced' : 'Existing',
            color: replacing ? Colors.orange : Colors.blue,
            fontSize: textTheme.labelMedium?.fontSize,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          ),
          onView: _openExistingDocument,
          isOpening: _openingExisting,
        ),
      if (newDocument != null)
        EmployeeLeaveDocumentTile(
          fileName: newDocument.name,
          extension: newDocument.extension ?? '',
          subtitle: _formatFileSize(newDocument.lengthSync()),
          trailingBadge: GenericChip(
            label: 'New',
            color: Colors.green,
            fontSize: textTheme.labelMedium?.fontSize,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          ),
          localImagePath: newDocument.path,
          onView: _openNewDocument,
          onRemove: () => setState(() => _newDocument = null),
          isOpening: _openingNew,
        ),
      OutlinedButton.icon(
        onPressed: _pickDocument,
        icon: const Icon(Icons.attach_file_rounded),
        label: Text(
          newDocument != null || existingUrl != null
              ? 'Choose Another File'
              : 'Choose File',
        ),
      ),
    ];
  }

  /// The employee (HR only) an edit can't change.
  Widget _fixedSummary(InvestmentDetailModel details) {
    if (!widget.showEmployee || details.employee.fullName.isEmpty) {
      return const SizedBox.shrink();
    }
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: Colors.blueGrey.withAlpha(40),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text('Employee', style: textTheme.labelMedium),
            Text(
              details.employee.displayName,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
