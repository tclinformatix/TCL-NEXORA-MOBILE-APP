import 'package:material_ui/material_ui.dart';

import '../../applicationTemplates/utils/template_paper_widgets.dart';

/// The paper a bank advice layout's live preview is drawn on.
///
/// It draws the *resolved* blocks the backend returns, never the template's
/// stored ones: placeholders are already substituted, the schedule's columns
/// chosen and every subtotal computed, by the same
/// `BankAdviceRenderer.resolve()` the PDF is built from. So anything decided
/// here is presentation only (sizes, colours) and the content cannot disagree
/// with the printed page.
///
/// No letterhead is drawn even when the layout asks for one: the preview shows
/// the *content* the company authors, while the header band is chrome that only
/// exists on the PDF — and an approximation would suggest the layout is under
/// the author's control when it is not.
class BankAdvicePreviewPaper extends StatelessWidget {
  final List<Map<String, dynamic>> blocks;
  final Color accent;
  final double bodyFontSize;
  final List<String> unknownPlaceholders;

  /// True for a layout with no blocks, which prints the reference letter.
  final bool showEmptyHint;

  const BankAdvicePreviewPaper({
    super.key,
    required this.blocks,
    required this.accent,
    required this.bodyFontSize,
    this.unknownPlaceholders = const [],
    this.showEmptyHint = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = TemplatePaperStyle(accent: accent, size: bodyFontSize);
    return TemplatePaperFrame(
      bodyFontSize: bodyFontSize,
      style: style,
      unknownPlaceholders: unknownPlaceholders,
      emptyHint: showEmptyHint
          ? 'This layout has no blocks, so it prints the built-in reference letter. Add a block to design your own.'
          : null,
      children: [
        for (final block in blocks) _AdviceBlock(block: block, style: style),
      ],
    );
  }
}

class _AdviceBlock extends StatelessWidget {
  final Map<String, dynamic> block;
  final TemplatePaperStyle style;

  const _AdviceBlock({required this.block, required this.style});

  String _text(String key) => block[key]?.toString() ?? '';

  bool _flag(String key) => block[key] == true;

  List<String> _strings(String key) {
    final value = block[key];
    return value is List ? [for (final e in value) e.toString()] : const [];
  }

  List<List<String>> _rows(dynamic value) {
    if (value is! List) return const [];
    return [
      for (final row in value)
        if (row is List) [for (final cell in row) cell?.toString() ?? ''],
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (block['__pending'] == true) {
      return PaperPendingBlock(type: block['type']?.toString() ?? '');
    }
    final accent = style.accent;

    switch (block['type']) {
      case 'ref_date':
        final ref = _flag('show_ref') && _text('reference').isNotEmpty
            ? '${_text('ref_label')}: ${_text('reference')}'
            : '';
        final date = _flag('show_date') && _text('date').isNotEmpty
            ? '${_text('date_label')}: ${_text('date')}'
            : '';
        final small = TextStyle(fontSize: style.size - 0.5);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(ref, style: small)),
              Text(date, style: small),
            ],
          ),
        );

      case 'recipient':
      case 'salutation':
      case 'body':
      case 'enclosure':
        return PaperProse(text: _text('rendered'), bottom: 12);

      case 'subject':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Subject: ${_text('rendered')}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              decoration: _flag('underline')
                  ? TextDecoration.underline
                  : TextDecoration.none,
            ),
          ),
        );

      case 'schedule_table':
        return _schedule(accent);

      case 'totals':
        return _totals(accent);

      case 'amount_in_words':
        final words = _text('words');
        if (words.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            '${_text('label')}: $words',
            style: TextStyle(
              fontSize: style.size - 0.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

      case 'signatory_block':
        return _signatory();

      case 'note':
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FA),
            borderRadius: BorderRadius.circular(4),
            border: Border(left: BorderSide(color: accent, width: 3)),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: style.size - 1),
            child: PaperProse(text: _text('rendered')),
          ),
        );

      case 'spacer':
        final height = block['height'];
        return SizedBox(height: height is num ? height.toDouble() : 12);

      default:
        return const SizedBox.shrink();
    }
  }

  // ── schedule ──────────────────────────────────────────────────────────────

  Widget _schedule(Color accent) {
    final headings = _strings('headings');
    final columns = _strings('columns');
    final weights = [
      for (final w
          in (block['weights'] is List ? block['weights'] as List : []))
        w is num ? w.toDouble() : 60.0,
    ];
    final groups = block['groups'];
    final showTotals = _flag('show_totals');
    final totalColumn = _text('total_column').isEmpty
        ? null
        : headings.indexOf(_text('total_column'));

    Widget table(List<List<String>> rows, String total) => _ScheduleTable(
      headings: headings,
      columns: columns,
      weights: weights,
      rows: rows,
      total: showTotals && totalColumn != null && totalColumn >= 0
          ? total
          : null,
      totalColumn: totalColumn ?? -1,
      accent: accent,
      style: style,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaperSectionHeading(_text('heading'), accent: accent),
          if (groups is List && groups.isNotEmpty) ...[
            for (final group in groups)
              if (group is Map)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          group['location']?.toString() ?? '',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w600,
                            fontSize: style.size - 1.5,
                          ),
                        ),
                      ),
                      table(
                        _rows(group['rows']),
                        group['subtotal']?.toString() ?? '',
                      ),
                    ],
                  ),
                ),
            if (showTotals)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Grand Total: ${_text('total_display')}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: style.size - 0.5,
                  ),
                ),
              ),
          ] else
            table(_rows(block['rows']), _text('total_display')),
        ],
      ),
    );
  }

  Widget _totals(Color accent) {
    final size = style.size - 0.5;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          children: [
            if (_flag('show_employee_count'))
              TableRow(
                children: [
                  PaperCell(
                    'Number of Employees',
                    TextStyle(
                      fontSize: size,
                      color: TemplatePaperStyle.mutedColor,
                    ),
                    right: true,
                  ),
                  PaperCell(
                    _text('employee_count'),
                    TextStyle(fontSize: size, fontWeight: FontWeight.w600),
                    right: true,
                  ),
                ],
              ),
            TableRow(
              children: [
                PaperCell(
                  _text('label'),
                  TextStyle(fontSize: size, fontWeight: FontWeight.w700),
                  right: true,
                ),
                PaperCell(
                  _text('total'),
                  TextStyle(
                    fontSize: size,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                  right: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _signatory() {
    final small = TextStyle(fontSize: style.size - 0.5);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DefaultTextStyle.merge(
            style: small,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PaperProse(text: _text('closing_rendered')),
                PaperProse(text: _text('company_rendered')),
              ],
            ),
          ),
          // Room for a wet signature: a bank will not act on an unsigned
          // advice, so the space is part of the document.
          const SizedBox(height: 40),
          Container(
            width: TemplatePaperFrame.contentWidth * 0.36,
            padding: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              border: _flag('show_rule')
                  ? const Border(top: BorderSide(color: kPaperInk))
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text('name_rendered'),
                  style: small.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(_text('designation_rendered'), style: small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One schedule table: a tinted header, the rows, and — when the total is
/// shown — a row under the column it sums. Column widths follow the server's
/// `weights`, sized off the widest value each column holds.
class _ScheduleTable extends StatelessWidget {
  final List<String> headings;
  final List<String> columns;
  final List<double> weights;
  final List<List<String>> rows;

  /// The total to print under [totalColumn]; null prints no total row.
  final String? total;
  final int totalColumn;
  final Color accent;
  final TemplatePaperStyle style;

  const _ScheduleTable({
    required this.headings,
    required this.columns,
    required this.weights,
    required this.rows,
    required this.total,
    required this.totalColumn,
    required this.accent,
    required this.style,
  });

  bool _isMoney(int index) =>
      index < columns.length && columns[index] == 'amount';

  @override
  Widget build(BuildContext context) {
    if (headings.isEmpty) return const SizedBox.shrink();
    final small = style.small;
    final bold = small.copyWith(fontWeight: FontWeight.w700);

    return Table(
      border: TableBorder.all(color: const Color(0xFFDEE2E6)),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: {
        for (var i = 0; i < headings.length; i++)
          i: FlexColumnWidth(i < weights.length ? weights[i] : 60),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.07)),
          children: [
            for (final heading in headings)
              PaperCell(heading, bold, center: true),
          ],
        ),
        if (rows.isEmpty)
          TableRow(
            children: [
              for (var i = 0; i < headings.length; i++)
                PaperCell(
                  i == 0 ? 'No employees on this schedule.' : '',
                  small.copyWith(color: TemplatePaperStyle.mutedColor),
                ),
            ],
          )
        else
          for (final row in rows)
            TableRow(
              children: [
                for (var i = 0; i < headings.length; i++)
                  PaperCell(
                    i < row.length ? row[i] : '',
                    small,
                    right: _isMoney(i),
                  ),
              ],
            ),
        if (total != null && rows.isNotEmpty)
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFF1F3F5)),
            children: [
              for (var i = 0; i < headings.length; i++)
                PaperCell(
                  i == totalColumn
                      ? total!
                      : (i == totalColumn - 1 ? 'Total' : ''),
                  bold,
                  right: true,
                ),
            ],
          ),
      ],
    );
  }
}
