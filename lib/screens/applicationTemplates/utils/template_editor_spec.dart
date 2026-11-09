import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../models/applicationTemplates/template_block_models.dart';
import '../../../providers/applicationTemplateProviders/template_editor_base.dart';

/// Builds the options form of one block. [onChanged] is `(key, value,
/// {typing})` — [typing] is true for keystrokes, which the editor debounces for
/// longer than a tap.
typedef TemplateBlockFormBuilder =
    Widget Function(
      BuildContext context,
      DraftBlock block,
      TemplateCatalogue catalogue,
      bool readOnly,
      void Function(String key, dynamic value, {bool typing}) onChanged,
    );

/// Everything about a document the shared template editor draws but does not
/// know: its blocks' names, icons and option forms, what the preview paper
/// looks like, and the document's own switches on the Template tab.
///
/// The editor itself — the split view, the draggable tool sheet, the block
/// list, the zoomable preview — is the same for an application letter and a
/// bank advice; each document hands it one of these.
class TemplateEditorSpec {
  final String Function(String type) blockLabel;
  final IconData Function(String type) blockIcon;

  /// A line of the block's own text, so two blocks of one type (two notes) can
  /// be told apart while collapsed. Null when it has none.
  final String? Function(DraftBlock block) blockSummary;
  final TemplateBlockFormBuilder blockForm;

  /// The document drawn in the preview viewport.
  final Widget Function(BuildContext context, TemplateEditorBase editor)
  previewPaper;

  /// The document's own settings, shown on the Template tab under "Active".
  final Widget Function(
    BuildContext context,
    TemplateEditorBase editor,
    bool readOnly,
  )?
  templateSettings;

  /// The Name field's example, e.g. "Standard Loan Application".
  final String nameHint;

  /// What the body-size slider is the size of ("The size of the letter text").
  final String bodySizeHelp;

  /// What the accent colour is used for.
  final String accentHelp;

  const TemplateEditorSpec({
    required this.blockLabel,
    required this.blockIcon,
    required this.blockSummary,
    required this.blockForm,
    required this.previewPaper,
    required this.nameHint,
    this.templateSettings,
    this.bodySizeHelp = 'The size of the letter text, in points.',
    this.accentHelp =
        'Used for the company name, rules, headings and highlighted values.',
  });
}
