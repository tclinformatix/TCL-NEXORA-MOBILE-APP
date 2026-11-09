import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/template_block_models.dart';
import '../../applicationTemplates/utils/template_block_meta.dart';

/// Names and icons of the block types a bank advice layout may hold. Mirrors
/// the web's `BLOCK_META` and `BLOCK_SCHEMA` in
/// `service_payroll/utils/bank_advice_templates/blocks.py`.
const Map<String, TemplateBlockMeta> _meta = {
  'ref_date': TemplateBlockMeta('Reference & Date', Icons.tag_rounded),
  'recipient': TemplateBlockMeta('Recipient', Icons.apartment_rounded),
  'subject': TemplateBlockMeta('Subject', Icons.bookmark_border_rounded),
  'salutation': TemplateBlockMeta('Salutation', Icons.waving_hand_outlined),
  'body': TemplateBlockMeta('Instruction Body', Icons.notes_rounded),
  'schedule_table': TemplateBlockMeta(
    'Employee Schedule',
    Icons.table_rows_outlined,
  ),
  'totals': TemplateBlockMeta('Totals', Icons.calculate_outlined),
  'amount_in_words': TemplateBlockMeta(
    'Amount in Words',
    Icons.spellcheck_rounded,
  ),
  'signatory_block': TemplateBlockMeta(
    'Closing & Signature',
    Icons.draw_outlined,
  ),
  'enclosure': TemplateBlockMeta('Enclosure', Icons.attach_file_rounded),
  'note': TemplateBlockMeta('Note', Icons.sticky_note_2_outlined),
  'spacer': TemplateBlockMeta('Spacer', Icons.height_rounded),
};

String bankAdviceBlockLabel(String type) => _meta[type]?.label ?? type;

IconData bankAdviceBlockIcon(String type) =>
    _meta[type]?.icon ?? Icons.widgets_outlined;

/// Fields whose text may carry `{{placeholders}}`, by block type. Mirrors
/// `PLACEHOLDER_FIELDS` in the backend serializer; an unregistered key is
/// refused on save, so only these offer the insert menu.
const Map<String, List<String>> kBankAdvicePlaceholderFields = {
  'recipient': ['text'],
  'subject': ['text'],
  'salutation': ['text'],
  'body': ['text'],
  'enclosure': ['text'],
  'note': ['text'],
  'schedule_table': ['heading'],
  'signatory_block': ['closing', 'company_line', 'name', 'designation'],
};

/// Visible lines of a block's text field.
const Map<String, int> kBankAdviceTextFieldLines = {
  'body': 7,
  'recipient': 4,
  'enclosure': 2,
  'note': 3,
};

/// Bounds the backend enforces (`MAX_SPACER_HEIGHT`).
const int kBankAdviceSpacerMax = 200;

/// The field whose first line says what a collapsed block holds, so two blocks
/// of one type (two notes) can be told apart.
const Map<String, String> _summaryField = {
  'recipient': 'text',
  'subject': 'text',
  'salutation': 'text',
  'body': 'text',
  'enclosure': 'text',
  'note': 'text',
  'schedule_table': 'heading',
  'totals': 'label',
  'amount_in_words': 'label',
};

String? bankAdviceBlockSummary(DraftBlock block) {
  final field = _summaryField[block.type];
  return field == null ? null : firstTextLine(block.text(field));
}
