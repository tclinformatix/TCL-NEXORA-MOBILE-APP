import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/reports/report_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_formats.dart';

/// Horizontally scrollable API-driven report table with grouped rows,
/// subtotals, computed totals, serial numbers, formatting and alignment.
class ReportDataTable extends StatefulWidget {
  final List<ReportColumn> columns;
  final List<Map<String, dynamic>> rows;
  final bool serial;
  final bool grouped;
  final String? shareColumn;
  final Map<String, dynamic> totals;
  final int page;
  final int pageSize;

  const ReportDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.serial = false,
    this.grouped = false,
    this.shareColumn,
    this.totals = const {},
    this.page = 1,
    this.pageSize = 20,
  });

  @override
  State<ReportDataTable> createState() => _ReportDataTableState();
}

class _ReportDataTableState extends State<ReportDataTable> {
  final _horizontalController = ScrollController();

  @override
  void dispose() {
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.columns.isEmpty) {
      return Text(
        'No columns available',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }

    final columns = [
      if (widget.serial)
        const ReportColumn(
          key: '__serial__',
          label: 'S/L',
          format: 'int',
          align: 'center',
        ),
      ...widget.columns,
      if (widget.shareColumn != null)
        const ReportColumn(
          key: '__share__',
          label: 'Share',
          format: 'percent',
          align: 'right',
        ),
    ];
    final widths = [for (final column in columns) _columnWidth(column)];
    final totalWidth = widths.fold<double>(0, (sum, width) => sum + width);
    final shareTotal = _sumColumn(widget.shareColumn);
    var recordIndex = (widget.page - 1) * widget.pageSize;

    final table = SizedBox(
      width: totalWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildRow(
            context,
            columns: columns,
            widths: widths,
            values: {for (final column in columns) column.key: column.label},
            isHeader: true,
          ),
          for (final row in widget.rows) ...[
            if (_rowKind(row) == '__group__')
              _buildSpanningRow(
                context,
                row: row,
                width: totalWidth,
                isGroup: true,
              )
            else if (_rowKind(row) == '__subtotal__')
              _buildSubtotalRow(
                context,
                row: row,
                columns: columns,
                widths: widths,
              )
            else
              _buildRow(
                context,
                columns: columns,
                widths: widths,
                values: {
                  ...row,
                  if (widget.serial) '__serial__': ++recordIndex,
                  if (widget.shareColumn != null)
                    '__share__': _share(row, shareTotal),
                },
              ),
          ],
          if (widget.totals.isNotEmpty)
            _buildTotalsRow(context, columns: columns, widths: widths),
        ],
      ),
    );

    return Scrollbar(
      controller: _horizontalController,
      thumbVisibility: true,
      scrollbarOrientation: ScrollbarOrientation.bottom,
      child: SingleChildScrollView(
        controller: _horizontalController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 12),
        child: table,
      ),
    );
  }

  Widget _buildRow(
    BuildContext context, {
    required List<ReportColumn> columns,
    required List<double> widths,
    required Map<String, dynamic> values,
    bool isHeader = false,
    bool isTotal = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final background = isHeader
        ? AppTheme.primaryColor
        : isTotal
        ? colorScheme.primaryContainer.withAlpha(150)
        : Colors.transparent;
    return Container(
      decoration: BoxDecoration(
        color: background,
        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < columns.length; index++)
              _cell(
                context,
                column: columns[index],
                width: widths[index],
                value: values[columns[index].key],
                isHeader: isHeader,
                isTotal: isTotal,
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(
    BuildContext context, {
    required ReportColumn column,
    required double width,
    required dynamic value,
    required bool isHeader,
    required bool isTotal,
  }) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Align(
          alignment: _alignment(column.align),
          child: Text(
            isHeader
                ? value?.toString() ?? ''
                : ReportValueFormatter.format(value, column.format),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            textAlign: _textAlign(column.align),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: isHeader ? Colors.white : null,
              fontWeight: isHeader || isTotal ? FontWeight.bold : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpanningRow(
    BuildContext context, {
    required Map<String, dynamic> row,
    required double width,
    required bool isGroup,
  }) {
    final label = row['__label__']?.toString() ?? 'Group';
    final meta = row['__meta__'] is Map
        ? (row['__meta__'] as Map).entries
              .where(
                (entry) => entry.value?.toString().trim().isNotEmpty == true,
              )
              .map((entry) => '${entry.key}: ${entry.value}')
              .join(' · ')
        : '';
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      color: isGroup
          ? AppTheme.primaryColor.withAlpha(220)
          : Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        meta.isEmpty ? label : '$label — $meta',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: isGroup ? Colors.white : null,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSubtotalRow(
    BuildContext context, {
    required Map<String, dynamic> row,
    required List<ReportColumn> columns,
    required List<double> widths,
  }) {
    final values = Map<String, dynamic>.from(row);
    final firstDataKey = columns
        .firstWhere(
          (column) => column.key != '__serial__',
          orElse: () => columns.first,
        )
        .key;
    values[firstDataKey] = row['__label__'] ?? 'Subtotal';
    if (widget.serial) values['__serial__'] = '';
    return _buildRow(
      context,
      columns: columns,
      widths: widths,
      values: values,
      isTotal: true,
    );
  }

  Widget _buildTotalsRow(
    BuildContext context, {
    required List<ReportColumn> columns,
    required List<double> widths,
  }) {
    final values = <String, dynamic>{};
    final firstDataKey = columns
        .firstWhere(
          (column) => column.key != '__serial__',
          orElse: () => columns.first,
        )
        .key;
    values[firstDataKey] = 'Total';
    for (final entry in widget.totals.entries) {
      if (entry.value?.toString().toLowerCase() == 'sum') {
        values[entry.key] = _sumColumn(entry.key);
      }
    }
    return _buildRow(
      context,
      columns: columns,
      widths: widths,
      values: values,
      isTotal: true,
    );
  }

  double _sumColumn(String? key) {
    if (key == null) return 0;
    return widget.rows
        .where((row) => _rowKind(row).isEmpty)
        .fold<double>(0, (sum, row) => sum + _asNum(row[key]).toDouble());
  }

  num _share(Map<String, dynamic> row, double total) {
    if (total == 0 || widget.shareColumn == null) return 0;
    return _asNum(row[widget.shareColumn]) / total;
  }

  String _rowKind(Map<String, dynamic> row) =>
      row['__kind__']?.toString() ?? '';

  double _columnWidth(ReportColumn column) {
    if (column.key == '__serial__') return 54;
    if (column.key == '__share__') return 82;
    if (column.format == 'date' || column.format == 'datetime') return 100;
    if (column.align == 'right' || column.format == 'int') return 120;
    if (column.key.contains('name') || column.key.contains('reason')) {
      return 140;
    }
    return 120;
  }

  Alignment _alignment(String value) => switch (value.toLowerCase()) {
    'right' => Alignment.centerRight,
    'center' => Alignment.center,
    _ => Alignment.centerLeft,
  };

  TextAlign _textAlign(String value) => switch (value.toLowerCase()) {
    'right' => TextAlign.right,
    'center' => TextAlign.center,
    _ => TextAlign.left,
  };
}

class ReportValueFormatter {
  const ReportValueFormatter._();

  static String format(dynamic value, String format) {
    if (value == null || value.toString().trim().isEmpty) return '—';
    final normalized = format.toLowerCase();
    if (normalized == 'date' || normalized == 'datetime') {
      final parsed = value is DateTime
          ? value
          : DateTime.tryParse(value.toString());
      if (parsed != null) {
        return dateFormat(
          normalized == 'datetime' ? 'dd MMM yyyy, h:mm a' : 'dd MMM yyyy',
        ).format(parsed.toLocal());
      }
    }
    if (normalized == 'int') {
      final number = _asNum(value);
      return NumberFormat('#,##0').format(number);
    }
    if (normalized == 'number' || normalized == 'decimal') {
      final number = _asNum(value);
      return NumberFormat('#,##0.###').format(number);
    }
    if (normalized == 'currency' || normalized == 'money') {
      return NumberFormat('#,##0.00').format(_asNum(value));
    }
    if (normalized == 'percent' || normalized == 'percentage') {
      final number = _asNum(value).toDouble();
      return '${(number.abs() <= 1 ? number * 100 : number).toStringAsFixed(1)}%';
    }
    if (normalized == 'bool' || normalized == 'boolean') {
      return value == true || value.toString().toLowerCase() == 'true'
          ? 'Yes'
          : 'No';
    }
    return value.toString();
  }
}

num _asNum(dynamic value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}
