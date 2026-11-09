import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../models/applicationTemplates/template_block_models.dart';
import 'template_block_meta.dart';
import 'template_editor_widgets.dart';

/// The options of one block, driven by the block's type.
///
/// The field set mirrors `service_payroll/utils/application_templates/blocks.py`
/// exactly. That module is the authority; the serializer rejects on save
/// anything this form could get wrong, so a mismatch is a caught error rather
/// than a malformed template reaching the renderer.
///
/// Text fields are plain on purpose: the PDF renderer escapes its input and
/// splits on blank lines, so rich text would print as literal tags.
/// Placeholders are the formatting mechanism, inserted from the menu above each
/// field, and `**word**` is bold.
class TemplateBlockForm extends StatelessWidget {
  final DraftBlock block;
  final TemplateCatalogue catalogue;

  /// `(key, value, {typing})` — [typing] is true for keystrokes, which the
  /// editor debounces for longer than a tap.
  final void Function(String key, dynamic value, {bool typing}) onChanged;
  final bool readOnly;

  const TemplateBlockForm({
    super.key,
    required this.block,
    required this.catalogue,
    required this.onChanged,
    this.readOnly = false,
  });

  void _set(String key, dynamic value) => onChanged(key, value, typing: false);

  Widget _switch(String field, String label, [String? help]) {
    return EditorSwitchTile(
      title: label,
      subtitle: help,
      value: block.flag(field),
      onChanged: readOnly ? null : (value) => _set(field, value),
    );
  }

  Widget _text(
    String field,
    String label, {
    String? help,
    int? lines,
    bool placeholders = false,
  }) {
    return TemplateTextField(
      key: ValueKey('${block.id}.$field'),
      label: label,
      help: help,
      initialValue: block.text(field),
      lines: lines ?? kTextFieldLines[block.type] ?? 2,
      readOnly: readOnly,
      placeholders: placeholders ? catalogue.placeholders : null,
      onChanged: (value) => onChanged(field, value, typing: true),
    );
  }

  Widget _checklist(
    BuildContext context,
    String label,
    List<TemplateFieldOption> options,
    String emptyHint,
  ) {
    final chosen = block.list('fields');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        if (options.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(emptyHint),
          )
        else ...[
          for (final option in options)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(option.label),
              value: chosen.contains(option.key),
              onChanged: readOnly
                  ? null
                  : (checked) => _set('fields', [
                      // Keep the catalogue's order so the list reads the same
                      // however the boxes were ticked.
                      for (final candidate in options)
                        if (candidate.key == option.key
                            ? checked == true
                            : chosen.contains(candidate.key))
                          candidate.key,
                    ]),
            ),
          // An empty selection means "every field" on the backend; saying so
          // beats an author wondering why an empty list still prints rows.
          if (chosen.isEmpty)
            Text(
              'Nothing ticked — every field prints.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
        ],
      ],
    );
  }

  Widget _alignSegment(BuildContext context, IconData icon, String label) {
    final color = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (block.type) {
      case 'letterhead':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _switch('show_logo', 'Show company logo'),
            _switch('show_address', 'Show company address'),
            const SizedBox(height: 4),
            Text('Alignment', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<String>(
                groupValue:
                    const {
                      'left',
                      'center',
                      'right',
                    }.contains(block.text('align'))
                    ? block.text('align')
                    : 'center',
                children: {
                  'left': _alignSegment(
                    context,
                    Icons.format_align_left_rounded,
                    'Left',
                  ),
                  'center': _alignSegment(
                    context,
                    Icons.format_align_center_rounded,
                    'Center',
                  ),
                  'right': _alignSegment(
                    context,
                    Icons.format_align_right_rounded,
                    'Right',
                  ),
                },
                onValueChanged: (value) {
                  if (!readOnly && value != null) _set('align', value);
                },
              ),
            ),
          ],
        );

      case 'ref_date':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _text(
              'ref_format',
              'Reference format',
              help: 'Placeholders resolve when the document is generated.',
              lines: 1,
              placeholders: true,
            ),
            _switch('show_date', 'Show the date'),
          ],
        );

      case 'recipient':
        return _text(
          'text',
          'Recipient',
          help: 'One line per row; blank lines start a new paragraph.',
          placeholders: true,
        );
      case 'subject':
        return _text('text', 'Subject line', lines: 1, placeholders: true);
      case 'salutation':
        return _text('text', 'Salutation', lines: 1, placeholders: true);
      case 'body':
        return _text(
          'text',
          'Letter body',
          help:
              'Separate paragraphs with a blank line. **Double asterisks** make text bold.',
          placeholders: true,
        );
      case 'declaration':
        return _text('text', 'Declaration text', placeholders: true);
      case 'note':
        return _text('text', 'Note text', placeholders: true);

      case 'request_details':
        return _checklist(
          context,
          'Fields to print',
          catalogue.requestFields,
          'No request fields available for this module.',
        );
      case 'salary_context':
        return _checklist(
          context,
          'Figures to print',
          catalogue.salaryFields,
          'No salary fields available.',
        );

      case 'payroll_breakdown':
        return Column(
          children: [
            _switch('show_allowances', 'Show allowances'),
            _switch('show_deductions', 'Show deductions'),
            _switch('show_taxes', 'Show taxes'),
            _switch('show_outstanding', 'Show outstanding balances'),
          ],
        );

      case 'loan_history':
      case 'advance_history':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _switch(
              'show_status',
              'Show status and repayment conduct',
              'Conduct is Cleared / Running / In Arrears, computed from actual repayments.',
            ),
            _switch(
              'include_closed',
              'Include settled records',
              'Off prints only what is still being repaid.',
            ),
            const SizedBox(height: 4),
            TemplateNumberStepper(
              label: 'Maximum rows',
              unit: 'rows',
              value: block.integer('limit', 10),
              min: 1,
              max: kHistoryLimitMax,
              step: 1,
              enabled: !readOnly,
              onChanged: (value) => _set('limit', value),
            ),
          ],
        );

      case 'signatories':
        return Column(
          children: [
            _switch(
              'show_pending',
              'Show layers not yet actioned',
              'Off hides pending boxes — an incomplete chain then reads as complete.',
            ),
            _switch('show_comments', 'Show approver comments'),
          ],
        );

      case 'applicant_signature':
        return _text('label', 'Caption', lines: 1);

      case 'spacer':
        return TemplateNumberStepper(
          label: 'Height',
          unit: 'pt',
          value: block.integer('height', 12),
          min: 0,
          max: kSpacerHeightMax,
          step: 4,
          enabled: !readOnly,
          onChanged: (value) => _set('height', value),
        );

      default:
        return Text(
          'This block has no options.',
          style: Theme.of(context).textTheme.bodySmall,
        );
    }
  }
}
