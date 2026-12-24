import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_details_models.dart';
import '../../../providers/employeeProviders/employee_details_provider.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/add_employee_fields.dart';

/// Export Payroll Statement: the month and year to build the statement for, and
/// the format (PDF always, Excel with its own permission). The server builds the
/// file; it is saved to the Downloads folder and the sheet closes.
class EmployeePayrollExportModal extends StatefulWidget {
  const EmployeePayrollExportModal({super.key});

  @override
  State<EmployeePayrollExportModal> createState() =>
      _EmployeePayrollExportModalState();
}

class _EmployeePayrollExportModalState
    extends State<EmployeePayrollExportModal> {
  static final Map<String, String> _months = {
    for (var m = 1; m <= 12; m++)
      '$m': DateFormat.MMMM().format(DateTime(2000, m)),
  };

  late final DateTime _now = DateTime.now();
  late String _month = '${_now.month}';
  late String _year = '${_now.year}';
  EmployeePayrollFormat? _format;

  /// Two years back to two ahead, as the web offers.
  late final Map<String, String> _years = {
    for (var y = _now.year - 2; y <= _now.year + 2; y++) '$y': '$y',
  };

  Future<void> _export(EmployeeDetailsProvider provider) async {
    final format = _format ?? _defaultFormat(provider);
    final saved = await provider.exportPayroll(
      EmployeePayrollExportRequest(
        month: int.parse(_month),
        year: int.parse(_year),
        format: format,
      ),
    );
    if (saved && mounted) Navigator.pop(context);
  }

  EmployeePayrollFormat _defaultFormat(EmployeeDetailsProvider provider) =>
      provider.hasPdfExportPermission
      ? EmployeePayrollFormat.pdf
      : EmployeePayrollFormat.excel;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeDetailsProvider>();
    final theme = Theme.of(context);
    final detail = provider.detail;
    final format = _format ?? _defaultFormat(provider);
    final busy = provider.isExportingPayroll;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.description_rounded,
              title: 'Export Payroll Statement',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: ShapeDecoration(
                      color: context.statusColors.fill(StatusTone.neutral),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          detail?.displayName ?? '',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Employee ID: ${provider.employeeId ?? ''}',
                          style: theme.textTheme.labelLarge,
                        ),
                        Text(
                          'Pick the month and year of the statement.',
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  EmployeeFieldPair(
                    first: EmployeeChoiceField(
                      label: 'Month',
                      icon: Icons.calendar_month_rounded,
                      placeholder: 'Select Month',
                      isRequired: true,
                      options: _months,
                      value: _month,
                      onChanged: (value) =>
                          setState(() => _month = value ?? _month),
                    ),
                    second: EmployeeChoiceField(
                      label: 'Year',
                      icon: Icons.event_rounded,
                      placeholder: 'Select Year',
                      isRequired: true,
                      options: _years,
                      value: _year,
                      onChanged: (value) =>
                          setState(() => _year = value ?? _year),
                    ),
                  ),
                  if (provider.hasPdfExportPermission &&
                      provider.hasExcelExportPermission) ...[
                    const SizedBox(height: 16),
                    Text('Format', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child:
                          CupertinoSlidingSegmentedControl<
                            EmployeePayrollFormat
                          >(
                            groupValue: format,
                            thumbColor: theme.colorScheme.primaryContainer,
                            children: const {
                              EmployeePayrollFormat.pdf: _FormatSegment(
                                icon: Icons.picture_as_pdf_rounded,
                                label: 'PDF',
                              ),
                              EmployeePayrollFormat.excel: _FormatSegment(
                                icon: Icons.table_chart_rounded,
                                label: 'Excel',
                              ),
                            },
                            onValueChanged: (value) {
                              if (value == null) return;
                              setState(() => _format = value);
                            },
                          ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: busy ? null : () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton.icon(
                        onPressed: busy ? null : () => _export(provider),
                        icon: busy
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.download_rounded),
                        label: const Text('Export Statement'),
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

/// One option of the format control: an icon and its label.
class _FormatSegment extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FormatSegment({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [Icon(icon, size: 18), Text(label)],
      ),
    );
  }
}
