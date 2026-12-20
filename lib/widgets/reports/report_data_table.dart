import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/reports/report_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_formats.dart';

/// A whole report table at once, for the short ones (a breakdown). The detail
/// table, which can be thousands of rows long, is a `ReportSliverTable`.
class ReportDataTable extends StatefulWidget {
  final List<ReportColumn> columns;
  final List<Map<String, dynamic>> rows;
  final bool serial;
  final String? shareColumn;
  final Map<String, dynamic> totals;

  const ReportDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.serial = false,
    this.shareColumn,
    this.totals = const {},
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
    final layout = ReportTableLayout(
      columns: widget.columns,
      rows: widget.rows,
      serial: widget.serial,
      shareColumn: widget.shareColumn,
    );
    return Scrollbar(
      controller: _horizontalController,
      thumbVisibility: true,
      scrollbarOrientation: ScrollbarOrientation.bottom,
      child: SingleChildScrollView(
        controller: _horizontalController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 12),
        child: SizedBox(
          width: layout.width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              layout.header(context),
              for (var index = 0; index < widget.rows.length; index++)
                layout.row(context, index),
              if (widget.totals.isNotEmpty)
                layout.totals(context, widget.totals),
            ],
          ),
        ),
      ),
    );
  }
}

/// The columns of a report table and how each of its rows looks: header, group
/// band, record, subtotal and total.
class ReportTableLayout {
  ReportTableLayout({
    required List<ReportColumn> columns,
    required this.rows,
    bool serial = false,
    this.shareColumn,
  }) : _columns = [
         if (serial)
           const ReportColumn(
             key: _serialKey,
             label: 'S/L',
             format: 'int',
             align: 'center',
           ),
         ...columns,
         if (shareColumn != null)
           const ReportColumn(
             key: _shareKey,
             label: 'Share',
             format: 'percent',
             align: 'right',
           ),
       ] {
    // Numbers start again after each group band, as in the PDF and the Excel.
    var number = 0;
    _numbers = [
      for (final row in rows)
        switch (_kind(row)) {
          _groupKind => number = 0,
          _subtotalKind => number,
          _ => ++number,
        },
    ];
  }

  static const _serialKey = '__serial__';
  static const _shareKey = '__share__';
  static const _groupKind = '__group__';
  static const _subtotalKind = '__subtotal__';

  final List<Map<String, dynamic>> rows;
  final String? shareColumn;
  final List<ReportColumn> _columns;
  late final List<int> _numbers;
  late final List<double> _widths = [
    for (final column in _columns) _columnWidth(column),
  ];
  late final double width = _widths.fold(0, (sum, width) => sum + width);
  late final double _shareTotal = _sum(shareColumn);

  /// The column that carries the label of a subtotal or a total.
  late final String _labelKey = _columns
      .firstWhere(
        (column) => column.key != _serialKey,
        orElse: () => _columns.first,
      )
      .key;

  /// How many records [rows] holds, without the group bands and subtotals.
  late final int recordCount = rows.where((row) => _kind(row).isEmpty).length;

  Widget header(BuildContext context) => _row(context, {
    for (final column in _columns) column.key: column.label,
  }, isHeader: true);

  Widget row(BuildContext context, int index) {
    final row = rows[index];
    return switch (_kind(row)) {
      _groupKind => _groupBand(context, row),
      _subtotalKind => _row(context, {
        ...row,
        _labelKey: row['__label__'] ?? 'Subtotal',
        _serialKey: '',
      }, isTotal: true),
      _ => _row(context, {
        ...row,
        _serialKey: _numbers[index],
        if (shareColumn != null) _shareKey: _share(row),
      }),
    };
  }

  /// The total row of [totals], a column to `'sum'` or to a ready figure.
  ///
  /// [resolved] is the server's own totals. Without it [rows] are added up,
  /// which is not the report's total until all are here: [complete].
  Widget totals(
    BuildContext context,
    Map<String, dynamic> totals, {
    Map<String, dynamic>? resolved,
    bool complete = true,
  }) {
    return _row(context, {
      _labelKey: resolved == null && !complete ? 'Loaded rows' : 'Total',
      for (final MapEntry(:key, :value) in totals.entries)
        key:
            resolved?[key] ??
            (value?.toString().toLowerCase() == 'sum' ? _sum(key) : value),
    }, isTotal: true);
  }

  Widget _row(
    BuildContext context,
    Map<String, dynamic> values, {
    bool isHeader = false,
    bool isTotal = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isHeader
            ? AppTheme.primaryColor
            : isTotal
            ? colorScheme.primaryContainer.withAlpha(150)
            : null,
        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          for (var index = 0; index < _columns.length; index++)
            _cell(
              context,
              column: _columns[index],
              width: _widths[index],
              value: values[_columns[index].key],
              isHeader: isHeader,
              isTotal: isTotal,
            ),
        ],
      ),
    );
  }

  Widget _groupBand(BuildContext context, Map<String, dynamic> row) {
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
      color: AppTheme.primaryColor.withAlpha(220),
      child: Text(
        meta.isEmpty ? label : '$label — $meta',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  double _sum(String? key) {
    if (key == null) return 0;
    return rows
        .where((row) => _kind(row).isEmpty)
        .fold(0, (sum, row) => sum + _asNum(row[key]));
  }

  num _share(Map<String, dynamic> row) =>
      _shareTotal == 0 ? 0 : _asNum(row[shareColumn]) / _shareTotal * 100;

  static String _kind(Map<String, dynamic> row) =>
      row['__kind__']?.toString() ?? '';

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

  double _columnWidth(ReportColumn column) {
    if (column.key == _serialKey) return 54;
    if (column.key == _shareKey) return 82;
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
      // The server's percentages run 0–100, so 0.8 is under one percent.
      return '${_asNum(value).toDouble().toStringAsFixed(1)}%';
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
