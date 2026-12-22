import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../repositories/payrollRepositories/tax_summary_repository.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../utils/date_formats.dart';

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

/// `৳40,000.00`.
String formatTaxAmount(double amount) => _amountFormat.format(amount);

/// `12.50%` — the rate as the API holds it (already a percentage).
String formatTaxPercent(double rate) => '${rate.toStringAsFixed(2)}%';

String formatTaxDate(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy').format(dt);
}

String formatTaxDateTime(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy  hh:mm a').format(dt.toLocal());
}

/// `Jul 01, 2025 – Jun 30, 2026`.
String formatTaxFiscalRange(DateTime? start, DateTime? end) {
  if (start == null || end == null) return '—';
  return '${formatTaxDate(start)} – ${formatTaxDate(end)}';
}

Color taxStatusColor(bool isActive) => isActive ? Colors.green : Colors.grey;

String taxStatusLabel(bool isActive) => isActive ? 'Active' : 'Inactive';

/// A read-only date field that opens the date picker (the app's pattern for
/// every date in a filter or form). Shown as `dd-MM-yyyy`; [onChanged] gets the
/// picked day, or `null` when the clear button is tapped.
class TaxDateField extends StatefulWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool isRequired;
  final bool isDense;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool allowClear;

  const TaxDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
    this.isDense = false,
    this.firstDate,
    this.lastDate,
    this.allowClear = true,
  });

  @override
  State<TaxDateField> createState() => _TaxDateFieldState();
}

class _TaxDateFieldState extends State<TaxDateField> {
  static final DateFormat _display = DateFormat('dd-MM-yyyy');

  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.value),
  );

  String _text(DateTime? value) => value == null ? '' : _display.format(value);

  @override
  void didUpdateWidget(TaxDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The host owns the value (a provider resets it); mirror it.
    if (_controller.text != _text(widget.value)) {
      _controller.text = _text(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: widget.value ?? DateTime.now(),
      firstDate: widget.firstDate ?? DateTime(2000),
      lastDate: widget.lastDate ?? DateTime(2100),
    );
    if (picked != null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.value;
    return CustomTextFormField(
      controller: _controller,
      isDense: widget.isDense,
      isRequired: widget.isRequired,
      label: widget.label,
      hint: 'dd-MM-yyyy',
      isReadOnly: true,
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (current != null && widget.allowClear)
            IconButton(
              tooltip: 'Clear ${widget.label}',
              onPressed: () => widget.onChanged(null),
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          const Icon(Icons.calendar_today_outlined, size: 18),
          const SizedBox(width: 8),
        ],
      ),
      onTap: _pick,
      maxLines: 1,
    );
  }
}

/// One figure in a "total" tile: a coloured card with an icon, a caption and
/// the amount.
class TaxTotalTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const TaxTotalTile({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withAlpha(80)),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(label, style: theme.textTheme.labelLarge),
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The PDF / Excel choice behind one download button. Each format is offered
/// only when its permission is held (`export` → PDF, `excel_export` → Excel);
/// the whole button is absent when neither is.
class TaxExportButton extends StatelessWidget {
  final String tooltip;

  /// Called with the chosen format and, when [offersEmployeeList] is set,
  /// whether the report should list the taxed employees too.
  final void Function(TaxExportFormat format, bool withEmployees) onExport;
  final bool canPdf;
  final bool canExcel;

  /// Adds a "with employee list" variant of each format.
  final bool offersEmployeeList;

  /// Whether one of this button's exports is running.
  final bool isBusy;

  /// Lets a second download wait while another one is running.
  final bool isDisabled;

  const TaxExportButton({
    super.key,
    required this.onExport,
    required this.canPdf,
    required this.canExcel,
    this.offersEmployeeList = false,
    this.tooltip = 'Export',
    this.isBusy = false,
    this.isDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!canPdf && !canExcel) return const SizedBox.shrink();

    if (isBusy) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return PopupMenuButton<(TaxExportFormat, bool)>(
      tooltip: tooltip,
      enabled: !isDisabled,
      icon: const Icon(Icons.download_rounded),
      onSelected: (choice) => onExport(choice.$1, choice.$2),
      itemBuilder: (context) => [
        for (final (format, label, allowed) in [
          (TaxExportFormat.pdf, 'PDF', canPdf),
          (TaxExportFormat.excel, 'Excel', canExcel),
        ])
          if (allowed) ...[
            PopupMenuItem(
              value: (format, false),
              child: Text(
                offersEmployeeList ? '$label — summary' : 'Download $label',
              ),
            ),
            if (offersEmployeeList)
              PopupMenuItem(
                value: (format, true),
                child: Text('$label — with employees'),
              ),
          ],
      ],
    );
  }
}
