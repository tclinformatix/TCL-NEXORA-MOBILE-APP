import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/template_block_models.dart';

class TemplateBlockMeta {
  final String label;
  final IconData icon;

  const TemplateBlockMeta(this.label, this.icon);
}

const Map<String, TemplateBlockMeta> _meta = {
  'letterhead': TemplateBlockMeta('Letterhead', Icons.business_rounded),
  'ref_date': TemplateBlockMeta('Reference & Date', Icons.tag_rounded),
  'recipient': TemplateBlockMeta('Recipient', Icons.person_outline_rounded),
  'subject': TemplateBlockMeta('Subject', Icons.bookmark_border_rounded),
  'salutation': TemplateBlockMeta('Salutation', Icons.waving_hand_outlined),
  'body': TemplateBlockMeta('Body', Icons.notes_rounded),
  'request_details': TemplateBlockMeta(
    'Request Details',
    Icons.checklist_rounded,
  ),
  'payroll_breakdown': TemplateBlockMeta(
    'Payroll Breakdown',
    Icons.receipt_long_outlined,
  ),
  'salary_context': TemplateBlockMeta(
    'Salary & Affordability',
    Icons.account_balance_wallet_outlined,
  ),
  'loan_history': TemplateBlockMeta('Previous Loans', Icons.history_rounded),
  'advance_history': TemplateBlockMeta(
    'Previous Advances',
    Icons.history_rounded,
  ),
  'declaration': TemplateBlockMeta('Declaration', Icons.verified_user_outlined),
  'applicant_signature': TemplateBlockMeta(
    'Applicant Signature',
    Icons.draw_outlined,
  ),
  'signatories': TemplateBlockMeta(
    'Approval Signatures',
    Icons.groups_outlined,
  ),
  'note': TemplateBlockMeta('Note', Icons.sticky_note_2_outlined),
  'spacer': TemplateBlockMeta('Spacer', Icons.height_rounded),
};

String blockLabel(String type) => _meta[type]?.label ?? type;

IconData blockIcon(String type) => _meta[type]?.icon ?? Icons.widgets_outlined;

/// Block types whose text may carry `{{placeholders}}`, and the field holding
/// it. Mirrors `PLACEHOLDER_FIELDS` in the backend serializer.
const Map<String, String> kPlaceholderFields = {
  'ref_date': 'ref_format',
  'recipient': 'text',
  'subject': 'text',
  'salutation': 'text',
  'body': 'text',
  'declaration': 'text',
  'note': 'text',
};

/// Visible lines of each block's text field.
const Map<String, int> kTextFieldLines = {
  'body': 8,
  'declaration': 4,
  'note': 3,
  'recipient': 2,
};

/// A line of the block's own text, so two blocks of one type (two notes) can be
/// told apart while collapsed.
String? applicationBlockSummary(DraftBlock block) {
  final field = kPlaceholderFields[block.type];
  if (field == null) {
    return block.type == 'applicant_signature' ? block.text('label') : null;
  }
  return firstTextLine(block.text(field));
}

/// The first non-empty line of [text], or null.
String? firstTextLine(String text) {
  final line = text
      .split('\n')
      .map((l) => l.trim())
      .firstWhere((l) => l.isNotEmpty, orElse: () => '');
  return line.isEmpty ? null : line;
}
