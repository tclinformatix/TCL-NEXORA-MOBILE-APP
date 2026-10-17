import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../models/applicationTemplates/template_block_models.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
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
    return _BlockTextField(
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
                    const {'left', 'center', 'right'}.contains(block.text('align'))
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
            _NumberStepper(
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
        return _NumberStepper(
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

// ── text field with a placeholder menu ──────────────────────────────────────

class _BlockTextField extends StatefulWidget {
  final String label;
  final String? help;
  final String initialValue;
  final int lines;
  final bool readOnly;

  /// Null for a field that cannot carry placeholders.
  final List<TemplatePlaceholder>? placeholders;
  final ValueChanged<String> onChanged;

  const _BlockTextField({
    super.key,
    required this.label,
    required this.initialValue,
    required this.lines,
    required this.readOnly,
    required this.onChanged,
    this.help,
    this.placeholders,
  });

  @override
  State<_BlockTextField> createState() => _BlockTextFieldState();
}

class _BlockTextFieldState extends State<_BlockTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickPlaceholder() async {
    final key = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          _PlaceholderSheet(placeholders: widget.placeholders ?? const []),
    );
    if (key == null || !mounted) return;
    _insert('{{$key}}');
  }

  /// At the caret, not the end — an author is usually mid-sentence.
  void _insert(String token) {
    final text = _controller.text;
    final selection = _controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final next = text.replaceRange(start, end, token);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final hasMenu =
        widget.placeholders != null && widget.placeholders!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextFormField(
          label: widget.label,
          controller: _controller,
          enabled: !widget.readOnly,
          minLines: widget.lines,
          maxLines: widget.lines < 4 ? 6 : 14,
          textInputType: TextInputType.multiline,
          labelTrailing: hasMenu && !widget.readOnly
              ? TextButton.icon(
                  onPressed: _pickPlaceholder,
                  icon: const Icon(Icons.data_object_rounded, size: 18),
                  label: const Text('Insert placeholder'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                )
              : null,
          onChanged: (value) => widget.onChanged(value ?? ''),
        ),
        if (widget.help != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Text(
              widget.help!,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
      ],
    );
  }
}

/// The insert menu: placeholders grouped by where their value comes from.
class _PlaceholderSheet extends StatelessWidget {
  final List<TemplatePlaceholder> placeholders;

  const _PlaceholderSheet({required this.placeholders});

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<TemplatePlaceholder>>{};
    for (final entry in placeholders.where((p) => p.available)) {
      groups.putIfAbsent(entry.group, () => []).add(entry);
    }
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.0),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.data_object_rounded,
              title: 'Insert placeholder',
              onClose: () => Navigator.pop(context),
            ),
            for (final group in groups.entries) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
                  child: Text(
                    group.key.toUpperCase(),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontSize: theme.textTheme.labelLarge?.fontSize
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: group.value.length,
                itemBuilder: (context, index) {
                  final entry = group.value[index];
                  return ListTile(
                    dense: true,
                    title: Text(entry.label),
                    trailing: Text(
                      entry.key,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                    onTap: () => Navigator.pop(context, entry.key),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NumberStepper extends StatelessWidget {
  final String label;
  final String unit;
  final int value;
  final int min;
  final int max;
  final int step;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const _NumberStepper({
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
        IconButton.outlined(
          tooltip: 'Decrease',
          visualDensity: VisualDensity.compact,
          onPressed: enabled && value > min
              ? () => onChanged((value - step).clamp(min, max))
              : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 72,
          child: Text(
            '$value $unit',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton.outlined(
          tooltip: 'Increase',
          visualDensity: VisualDensity.compact,
          onPressed: enabled && value < max
              ? () => onChanged((value + step).clamp(min, max))
              : null,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}
