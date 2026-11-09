import 'package:material_ui/material_ui.dart';

import 'template_paper_widgets.dart';

export 'template_paper_widgets.dart' show proseSpans;

/// The paper the live preview is drawn on.
///
/// It draws the *resolved* blocks the backend returns, never the template's
/// stored ones: placeholders are already substituted, each block's field
/// selection applied and the signature boxes filtered, by the same
/// `ApplicationRenderer.resolve()` the PDF is built from. So anything decided
/// here is presentation only (sizes, colours) and the content cannot disagree
/// with the printed page.
///
/// Laid out at A4 width in points (595) with the body size in points, so
/// line breaks and density read roughly as they print. The viewport scales the
/// whole sheet to the screen.
class TemplatePreviewPaper extends StatelessWidget {
  static const double pageWidth = TemplatePaperFrame.pageWidth;
  static const double pageMinHeight = TemplatePaperFrame.pageMinHeight;

  final List<Map<String, dynamic>> blocks;
  final Color accent;
  final double bodyFontSize;
  final List<String> unknownPlaceholders;

  /// True for a template with no blocks, which prints with the built-in layout.
  final bool showEmptyHint;

  const TemplatePreviewPaper({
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
          ? 'This template has no blocks, so it prints with the built-in layout. Add a block to design your own.'
          : null,
      children: [
        for (final block in blocks)
          _PaperBlock(
            block: block,
            style: style,
            contentWidth: TemplatePaperFrame.contentWidth,
          ),
      ],
    );
  }
}

// ── blocks ──────────────────────────────────────────────────────────────────

class _PaperBlock extends StatelessWidget {
  final Map<String, dynamic> block;
  final TemplatePaperStyle style;
  final double contentWidth;

  const _PaperBlock({
    required this.block,
    required this.style,
    required this.contentWidth,
  });

  String _text(String key) => block[key]?.toString() ?? '';

  bool _flag(String key) => block[key] == true;

  List<Map<String, dynamic>> _maps(String key) {
    final value = block[key];
    return value is List
        ? [
            for (final entry in value)
              if (entry is Map) entry.cast<String, dynamic>(),
          ]
        : const [];
  }

  @override
  Widget build(BuildContext context) {
    if (block['__pending'] == true) {
      return PaperPendingBlock(type: block['type']?.toString() ?? '');
    }

    final accent = style.accent;
    switch (block['type']) {
      case 'letterhead':
        return _letterhead(accent);
      case 'ref_date':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Ref: ${_text('reference').isEmpty ? '—' : _text('reference')}',
                  style: TextStyle(
                    fontSize: style.size - 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_flag('show_date'))
                Text(
                  'Date: ${_text('date')}',
                  style: TextStyle(
                    fontSize: style.size - 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        );
      case 'recipient':
      case 'body':
        return PaperProse(text: _text('rendered'), bottom: 12);
      case 'subject':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Subject: ${_text('rendered')}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: style.size + 1,
              fontWeight: FontWeight.w700,
              color: accent,
              decoration: TextDecoration.underline,
              decorationColor: accent,
            ),
          ),
        );
      case 'salutation':
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _text('rendered'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
      case 'request_details':
        return _section(
          'Request Details',
          _KeyValueGrid(rows: _maps('rows'), accent: accent, style: style),
        );
      case 'salary_context':
        return _section(
          'Salary & Affordability',
          _KeyValueGrid(rows: _maps('rows'), accent: accent, style: style),
        );
      case 'payroll_breakdown':
        return _payrollBreakdown(accent);
      case 'loan_history':
      case 'advance_history':
        return _history(accent);
      case 'declaration':
        return _section('Declaration', PaperProse(text: _text('rendered')));
      case 'applicant_signature':
        return _applicantSignature();
      case 'signatories':
        return _signatories();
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

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaperSectionHeading(title, accent: style.accent),
        child,
      ],
    ),
  );

  Widget _letterhead(Color accent) {
    final align = switch (_text('align')) {
      'left' => CrossAxisAlignment.start,
      'right' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.center,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: align,
        children: [
          if (_flag('show_logo')) ...[
            _flag('logo_available')
                ? const _SmallBadge(
                    icon: Icons.image_outlined,
                    label: 'Company logo',
                    color: TemplatePaperStyle.mutedColor,
                  )
                : const _SmallBadge(
                    icon: Icons.warning_amber_rounded,
                    label: 'No logo uploaded for this company',
                    color: Color(0xFF997404),
                  ),
            const SizedBox(height: 6),
          ],
          Text(
            _text('company_name').isEmpty ? '—' : _text('company_name'),
            textAlign: switch (_text('align')) {
              'left' => TextAlign.left,
              'right' => TextAlign.right,
              _ => TextAlign.center,
            },
            style: TextStyle(
              fontSize: style.size + 4,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          if (_flag('show_address') && _text('company_address').isNotEmpty)
            Text(
              _text('company_address'),
              textAlign: TextAlign.center,
              style: style.muted,
            ),
          const SizedBox(height: 6),
          Container(height: 2, color: accent),
        ],
      ),
    );
  }

  Widget _payrollBreakdown(Color accent) {
    final groups = <({String label, List<Map<String, dynamic>> rows})>[];
    final raw = block['groups'];
    if (raw is List) {
      for (final entry in raw) {
        // The server sends each group as a `[label, rows]` pair.
        if (entry is List && entry.length == 2 && entry[1] is List) {
          groups.add((
            label: entry[0]?.toString() ?? '',
            rows: [
              for (final row in entry[1] as List)
                if (row is Map) row.cast<String, dynamic>(),
            ],
          ));
        }
      }
    }
    return _section(
      _text('title').isEmpty ? 'Payroll Breakdown' : _text('title'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (groups.isEmpty)
            Text('No payroll figures to show.', style: style.muted),
          for (final group in groups) ...[
            Container(
              color: accent.withValues(alpha: 0.10),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              child: Text(
                group.label,
                style: TextStyle(
                  fontSize: style.size - 1.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            _KeyValueGrid(
              rows: group.rows,
              accent: accent,
              style: style,
              labelSuffix: ':',
              alignValuesRight: true,
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }

  Widget _history(Color accent) {
    final rows = _maps('rows');
    final showStatus = _flag('show_status');
    final small = style.small;
    return _section(
      _text('title'),
      rows.isEmpty
          ? Text(
              'No previous records — this prints as “None on record”.',
              style: style.muted.copyWith(fontStyle: FontStyle.italic),
            )
          : Table(
              border: TableBorder.all(color: const Color(0xFFDEE2E6)),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: {
                0: const FixedColumnWidth(22),
                1: const FlexColumnWidth(1.5),
                2: const FlexColumnWidth(1.2),
                3: const FlexColumnWidth(1.2),
                4: const FlexColumnWidth(0.9),
                5: const FlexColumnWidth(1.1),
                6: const FlexColumnWidth(1.2),
                if (showStatus) 7: const FlexColumnWidth(1.2),
                if (showStatus) 8: const FlexColumnWidth(1.2),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: Color(0xFFF1F3F5)),
                  children: [
                    for (final head in [
                      'S/L',
                      'Type',
                      'Date',
                      'Amount',
                      'Inst.',
                      'Paid',
                      'Outstanding',
                      if (showStatus) 'Status',
                      if (showStatus) 'Conduct',
                    ])
                      PaperCell(
                        head,
                        small.copyWith(fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
                for (var i = 0; i < rows.length; i++)
                  TableRow(
                    children: [
                      PaperCell('${i + 1}', small),
                      PaperCell(rows[i]['type']?.toString() ?? '', small),
                      PaperCell(rows[i]['date']?.toString() ?? '', small),
                      PaperCell(
                        rows[i]['amount']?.toString() ?? '',
                        small,
                        right: true,
                      ),
                      PaperCell(
                        rows[i]['installments']?.toString() ?? '',
                        small,
                        right: true,
                      ),
                      PaperCell(
                        rows[i]['paid']?.toString() ?? '',
                        small,
                        right: true,
                      ),
                      PaperCell(
                        rows[i]['outstanding']?.toString() ?? '',
                        small,
                        right: true,
                      ),
                      if (showStatus)
                        PaperCell(rows[i]['status']?.toString() ?? '', small),
                      if (showStatus)
                        PaperCell(
                          rows[i]['conduct']?.toString() ?? '',
                          small.copyWith(
                            fontWeight: FontWeight.w700,
                            color: switch (rows[i]['conduct']) {
                              'Cleared' => const Color(0xFF198754),
                              'In Arrears' => const Color(0xFFDC3545),
                              _ => accent,
                            },
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }

  Widget _applicantSignature() {
    final name = _text('name');
    final id = _text('employee_id');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 220,
          child: Container(
            margin: const EdgeInsets.only(top: 34),
            padding: const EdgeInsets.only(top: 4),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF333333))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  [id, _text('label')].where((e) => e.isNotEmpty).join(' · '),
                  style: style.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _signatories() {
    final boxes = _maps('boxes');
    return _section(
      'Approvals',
      boxes.isEmpty
          ? Text(
              'No approval layers to show.',
              style: style.muted.copyWith(fontStyle: FontStyle.italic),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                // Five to a line, the way the PDF lays them out.
                const gap = 6.0;
                final width = (constraints.maxWidth - gap * 4) / 5;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final box in boxes)
                      SizedBox(
                        width: width,
                        child: _SignatoryBox(box: box, style: style),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _KeyValueGrid extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final Color accent;
  final TemplatePaperStyle style;
  final String labelSuffix;
  final bool alignValuesRight;

  const _KeyValueGrid({
    required this.rows,
    required this.accent,
    required this.style,
    this.labelSuffix = '',
    this.alignValuesRight = false,
  });

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final pairs = <List<Map<String, dynamic>>>[];
    for (var i = 0; i < rows.length; i += 2) {
      pairs.add(rows.sublist(i, i + 2 > rows.length ? rows.length : i + 2));
    }
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFDEE2E6)),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        children: [
          for (var i = 0; i < pairs.length; i++)
            Container(
              color: i.isEven ? const Color(0xFFF8F9FA) : Colors.white,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var j = 0; j < 2; j++)
                    Expanded(
                      child: j < pairs[i].length
                          ? _KeyValueCell(
                              row: pairs[i][j],
                              accent: accent,
                              style: style,
                              labelSuffix: labelSuffix,
                              alignValueRight: alignValuesRight,
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _KeyValueCell extends StatelessWidget {
  final Map<String, dynamic> row;
  final Color accent;
  final TemplatePaperStyle style;
  final String labelSuffix;
  final bool alignValueRight;

  const _KeyValueCell({
    required this.row,
    required this.accent,
    required this.style,
    required this.labelSuffix,
    required this.alignValueRight,
  });

  @override
  Widget build(BuildContext context) {
    final isTotal = row['is_total'] == true;
    final value = row['value']?.toString() ?? '';
    final size = style.size - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              '${row['label'] ?? ''}$labelSuffix',
              style: TextStyle(
                fontSize: size,
                fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
                color: isTotal ? kPaperInk : TemplatePaperStyle.mutedColor,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 4,
            child: Text(
              value.isEmpty ? '—' : value,
              textAlign: alignValueRight ? TextAlign.right : TextAlign.left,
              style: TextStyle(
                fontSize: size,
                fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
                color: isTotal ? kPaperInk : accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignatoryBox extends StatelessWidget {
  final Map<String, dynamic> box;
  final TemplatePaperStyle style;

  const _SignatoryBox({required this.box, required this.style});

  static Color _statusColor(String status) => switch (status) {
    'Approved' => const Color(0xFF198754),
    'Rejected' => const Color(0xFFDC3545),
    'Overridden' => const Color(0xFF6F42C1),
    _ => const Color(0xFF6C757D),
  };

  @override
  Widget build(BuildContext context) {
    final status = box['status']?.toString() ?? 'Pending';
    final color = _statusColor(status);
    final small = style.small.copyWith(fontSize: style.size - 3);
    String text(String key) => box[key]?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: const Color(0xFFDEE2E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              status,
              style: small.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 18),
            padding: const EdgeInsets.only(top: 3),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF333333))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text('full_name').isEmpty ? '—' : text('full_name'),
                  style: small.copyWith(fontWeight: FontWeight.w700),
                ),
                if (text('designation_title').isNotEmpty)
                  Text(
                    text('designation_title'),
                    style: small.copyWith(color: TemplatePaperStyle.mutedColor),
                  ),
                if (text('department_name').isNotEmpty)
                  Text(
                    text('department_name'),
                    style: small.copyWith(color: TemplatePaperStyle.mutedColor),
                  ),
                if (text('action_at').isNotEmpty)
                  Text(
                    text('action_at'),
                    style: small.copyWith(color: TemplatePaperStyle.mutedColor),
                  ),
                if (text('comments').isNotEmpty)
                  Text(
                    '“${text('comments')}”',
                    style: small.copyWith(fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SmallBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 8.5, color: color)),
        ],
      ),
    );
  }
}
