import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/manual_tax_models.dart';
import '../../../providers/payrollProviders/manual_tax_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/forms/read_only_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/tax_utils.dart';

// ── Form (create / edit) ──────────────────────────────────────────────────────

/// Create and edit form for a manual tax. It validates locally and pops the
/// request payload; the caller sends it (`ManualTaxProvider.create…` /
/// `update…`).
///
/// Create picks an employee of the list's company (server-searched through the
/// provider's `formEmployeeOptions`, which the caller loads before opening);
/// edit shows the company and the employee read-only — only the amount can
/// change, and a different employee is a new record.
class ManualTaxFormModal extends StatefulWidget {
  final String companyName;
  final ManualTaxModel? initial;

  const ManualTaxFormModal({
    super.key,
    required this.companyName,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<ManualTaxFormModal> createState() => _ManualTaxFormModalState();
}

class _ManualTaxFormModalState extends State<ManualTaxFormModal> {
  final _amountController = TextEditingController();
  final _employeeSearchController = TextEditingController();

  Timer? _employeeDebounce;
  String? _employeeId;

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    if (record != null) {
      _amountController.text = record.amount.toStringAsFixed(2);
    } else {
      _employeeSearchController.addListener(_onEmployeeSearchChanged);
    }
  }

  @override
  void dispose() {
    _employeeDebounce?.cancel();
    _amountController.dispose();
    _employeeSearchController.dispose();
    super.dispose();
  }

  // The employee list is server-searched: the dropdown only filters what is
  // loaded unless the search text is sent on.
  void _onEmployeeSearchChanged() {
    _employeeDebounce?.cancel();
    _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ManualTaxProvider>().searchFormEmployees(
        _employeeSearchController.text,
      );
    });
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final amount = double.tryParse(_amountController.text.trim());

    if (!widget.isEdit && _employeeId == null) {
      _warn('Please select an employee');
      return;
    }
    if (amount == null || amount <= 0) {
      _warn('Please enter a tax amount above zero');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'employee': _employeeId,
      'amount': amount.toStringAsFixed(2),
    });
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.initial;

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
              title: widget.isEdit ? 'Edit Manual Tax' : 'Add Manual Tax',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  ReadOnlyField(
                    label: 'Company',
                    value: record?.companyName.isNotEmpty == true
                        ? record!.companyName
                        : widget.companyName,
                  ),
                  const SizedBox(height: 16),

                  if (record != null)
                    ReadOnlyField(
                      label: 'Employee',
                      value: record.employeeName.isEmpty
                          ? record.employeeId
                          : '${record.employeeId} - ${record.employeeName}',
                    )
                  else
                    Consumer<ManualTaxProvider>(
                      builder: (context, provider, _) {
                        final options = provider.formEmployeeOptions;
                        return EntityFilterDropdown<ManualTaxEmployeeOption>(
                          isRequired: true,
                          label: 'Employee',
                          icon: Icons.person_outline_rounded,
                          defaultValue: 'Select Employee',
                          searchHint: 'Search by name or ID',
                          items: options.items,
                          displayText: (e) => e.label,
                          idOf: (e) => e.employeeId,
                          selectedId: _employeeId,
                          searchController: _employeeSearchController,
                          hasMore: options.hasMore,
                          isLoadingMore: options.isLoadingMore,
                          onLoadMore: provider.loadMoreFormEmployees,
                          onChanged: (id) {
                            setState(() => _employeeId = id as String?);
                            _employeeSearchController.clear();
                          },
                        );
                      },
                    ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _amountController,
                    label: 'Tax Amount (৳)',
                    hint: '0.00',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [InputFormatting.toDecimalPlaces()],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A fixed amount taken as this employee\'s tax, in place of '
                    'the amount worked out from the tax brackets.',
                    style: Theme.of(context).textTheme.labelLarge,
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
                      widget.isEdit ? 'Update Manual Tax' : 'Add Manual Tax',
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

// ── Details (read-only) ───────────────────────────────────────────────────────

/// What the list row says about a manual tax. The details endpoint answers the
/// same serializer, so there is nothing more to fetch; actions (edit, delete,
/// history) live on the list card.
class ManualTaxDetailsModal extends StatelessWidget {
  final ManualTaxModel record;

  const ManualTaxDetailsModal({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.payments_outlined,
              title: 'Manual Tax Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    record.employeeName.isEmpty
                        ? record.employeeId
                        : record.employeeName,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (record.employeeName.isNotEmpty)
                    Text(record.employeeId, style: theme.textTheme.labelLarge),
                  const SizedBox(height: 16),

                  TaxTotalTile(
                    icon: Icons.payments_outlined,
                    color: AppTheme.primaryColor,
                    label: 'Fixed Tax Amount',
                    value: formatTaxAmount(record.amount),
                  ),
                  const SizedBox(height: 12),

                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Record Information',
                    rows: [
                      InfoRow(
                        icon: Icons.apartment_rounded,
                        label: 'Company',
                        value: record.companyName.isEmpty
                            ? '—'
                            : record.companyName,
                      ),
                      InfoRow(
                        icon: Icons.badge_outlined,
                        label: 'Employee ID',
                        value: record.employeeId.isEmpty
                            ? '—'
                            : record.employeeId,
                      ),
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Created',
                        value: formatTaxDateTime(record.createdAt),
                      ),
                      InfoRow(
                        icon: Icons.update_rounded,
                        label: 'Last Updated',
                        value: formatTaxDateTime(record.updatedAt),
                      ),
                    ],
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
