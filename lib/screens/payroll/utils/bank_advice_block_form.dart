import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../models/applicationTemplates/template_block_models.dart';
import '../../../theme/app_theme.dart';
import '../../applicationTemplates/utils/template_editor_widgets.dart';
import 'bank_advice_block_meta.dart';

/// The options of one bank advice block, driven by the block's type.
///
/// The field set mirrors `service_payroll/utils/bank_advice_templates/blocks.py`
/// exactly. That module is the authority; the serializer rejects on save
/// anything this form could get wrong, so a mismatch is a caught error rather
/// than a malformed template reaching the renderer.
///
/// Text fields are plain on purpose: the PDF renderer escapes its input and
/// splits on blank lines, so rich text would print as literal tags.
/// Placeholders are the formatting mechanism, inserted from the menu above each
/// field, and `**word**` is bold.
class BankAdviceBlockForm extends StatelessWidget {
  final DraftBlock block;
  final TemplateCatalogue catalogue;

  /// `(key, value, {typing})` — [typing] is true for keystrokes, which the
  /// editor debounces for longer than a tap.
  final void Function(String key, dynamic value, {bool typing}) onChanged;
  final bool readOnly;

  const BankAdviceBlockForm({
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

  /// A text field; it offers the placeholder menu only where the backend
  /// accepts placeholders.
  Widget _text(String field, String label, {String? help, int? lines}) {
    final placeholders =
        kBankAdvicePlaceholderFields[block.type]?.contains(field) ?? false;
    return TemplateTextField(
      key: ValueKey('${block.id}.$field'),
      label: label,
      help: help,
      initialValue: block.text(field),
      lines: lines ?? kBankAdviceTextFieldLines[block.type] ?? 2,
      readOnly: readOnly,
      placeholders: placeholders ? catalogue.placeholders : null,
      onChanged: (value) => onChanged(field, value, typing: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (block.type) {
      case 'ref_date':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _switch(
              'show_ref',
              'Show the reference number',
              'The number the bank quotes back when it queries the letter.',
            ),
            _text('ref_label', 'Reference label', lines: 1),
            _switch('show_date', 'Show the date'),
            _text('date_label', 'Date label', lines: 1),
          ],
        );

      case 'recipient':
        return _text(
          'text',
          'Recipient',
          help: 'One line per row — designation, bank, branch, city.',
        );

      case 'subject':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _text('text', 'Subject line', lines: 1),
            _switch('underline', 'Underline the subject'),
          ],
        );

      case 'salutation':
        return _text('text', 'Salutation', lines: 1);

      case 'body':
        return _text(
          'text',
          'Instruction to the bank',
          help:
              'Separate paragraphs with a blank line. **Double asterisks** make text bold. This is the sentence the bank acts on, so it must name the account to debit and the amount.',
        );

      case 'enclosure':
        return _text('text', 'Enclosure line');

      case 'note':
        return _text('text', 'Note text');

      case 'schedule_table':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _text('heading', 'Table heading', lines: 1),
            const SizedBox(height: 4),
            Text(
              'Columns, in print order',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            _ColumnPicker(
              available: catalogue.scheduleColumns,
              selected: block.list('columns'),
              readOnly: readOnly,
              onChanged: (next) => _set('columns', next),
            ),
            _switch(
              'group_by_location',
              'One table per location',
              'Each site gets its own sub-table and subtotal, with a grand total underneath. What a bank wants when one letter covers several sites.',
            ),
            _switch('show_totals', 'Show the total row'),
          ],
        );

      case 'totals':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _text('label', 'Total label', lines: 1),
            _switch('show_employee_count', 'Show the number of employees'),
          ],
        );

      case 'amount_in_words':
        return _text(
          'label',
          'Label',
          help:
              'The words are generated from the total — this is only what precedes them.',
          lines: 1,
        );

      case 'signatory_block':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _text('closing', 'Closing line', lines: 1),
            _text(
              'company_line',
              'Company line',
              help: 'Usually “Yours faithfully,” then the company name.',
              lines: 2,
            ),
            _text('name', 'Signatory name', lines: 1),
            _text('designation', 'Signatory designation', lines: 1),
            _switch(
              'show_rule',
              'Draw a signature rule',
              'A bank will not act on an unsigned advice, so the space for the signature is part of the document.',
            ),
          ],
        );

      case 'spacer':
        return TemplateNumberStepper(
          label: 'Height',
          unit: 'pt',
          value: block.integer('height', 12),
          min: 0,
          max: kBankAdviceSpacerMax,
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

/// The schedule's columns, in the order they will print.
///
/// Ordered rather than a checkbox set, unlike the application editor's field
/// pickers: the bank reads this table left to right and expects the shape it
/// has been receiving, so which columns appear is only half the decision.
class _ColumnPicker extends StatelessWidget {
  final List<TemplateFieldOption> available;
  final List<String> selected;
  final bool readOnly;
  final ValueChanged<List<String>> onChanged;

  const _ColumnPicker({
    required this.available,
    required this.selected,
    required this.readOnly,
    required this.onChanged,
  });

  String _labelOf(String key) {
    for (final column in available) {
      if (column.key == key) return column.label;
    }
    return key;
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= selected.length) return;
    final next = List<String>.of(selected);
    next.insert(target, next.removeAt(index));
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = [
      for (final column in available)
        if (!selected.contains(column.key)) column,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < selected.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _labelOf(selected[i]),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                if (!readOnly) ...[
                  IconButton(
                    tooltip: 'Move left',
                    visualDensity: VisualDensity.compact,
                    onPressed: i == 0 ? null : () => _move(i, -1),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Move right',
                    visualDensity: VisualDensity.compact,
                    onPressed: i == selected.length - 1
                        ? null
                        : () => _move(i, 1),
                    icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Remove column',
                    visualDensity: VisualDensity.compact,
                    color: AppTheme.dangerColor,
                    onPressed: () => onChanged([
                      for (final key in selected)
                        if (key != selected[i]) key,
                    ]),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ],
            ),
          ),
        if (selected.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'A schedule needs at least one column — this will not save as it stands.',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppTheme.dangerColor,
              ),
            ),
          ),
        if (!readOnly && remaining.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'Add column',
            onSelected: (key) => onChanged([...selected, key]),
            itemBuilder: (context) => [
              for (final column in remaining)
                PopupMenuItem(value: column.key, child: Text(column.label)),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  Text(
                    'Add column',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
