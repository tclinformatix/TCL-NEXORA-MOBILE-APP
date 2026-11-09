import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../providers/applicationTemplateProviders/template_editor_base.dart';
import '../../providers/payrollProviders/bank_advice_template_editor_provider.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../applicationTemplates/template_editor_view.dart';
import '../applicationTemplates/utils/template_editor_spec.dart';
import '../applicationTemplates/utils/template_editor_widgets.dart';
import 'utils/bank_advice_block_form.dart';
import 'utils/bank_advice_block_meta.dart';
import 'utils/bank_advice_preview_paper.dart';

/// What the editor route needs. Handed over by the template list, which has
/// already loaded the catalogue and knows which permissions the user holds.
class BankAdviceTemplateEditorArgs {
  final int companyId;

  /// The layout being edited; null to create one.
  final BankAdviceTemplateModel? template;
  final TemplateCatalogue catalogue;

  /// Whether the user may save (update for an existing layout, create for a
  /// new one). Without it the editor is a viewer.
  final bool canSave;

  const BankAdviceTemplateEditorArgs({
    required this.companyId,
    required this.catalogue,
    required this.canSave,
    this.template,
  });
}

/// Create or edit a bank advice layout, with the letter drawn above and the
/// controls below. The editor itself is [TemplateEditorView], shared with the
/// application template editor; this screen hands it the salary advice
/// letter's blocks, forms and paper.
///
/// Pops with `true` once something was saved, so the list can refresh.
/// Route-scoped provider: each visit owns its draft, and a back-press discards
/// it.
class BankAdviceTemplateEditorScreen extends StatelessWidget {
  final BankAdviceTemplateEditorArgs args;

  const BankAdviceTemplateEditorScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TemplateEditorBase>(
      create: (context) => BankAdviceTemplateEditorProvider(
        repository: context.read<BankAdviceRepository>(),
        companyId: args.companyId,
        catalogue: args.catalogue,
        template: args.template,
        canSave: args.canSave,
      ),
      child: TemplateEditorView(
        spec: bankAdviceTemplateEditorSpec,
        startOnTemplateTab: args.template == null,
      ),
    );
  }
}

/// The salary advice letter as the shared editor draws it.
final TemplateEditorSpec bankAdviceTemplateEditorSpec = TemplateEditorSpec(
  blockLabel: bankAdviceBlockLabel,
  blockIcon: bankAdviceBlockIcon,
  blockSummary: bankAdviceBlockSummary,
  nameHint: 'e.g. Standard Salary Advice',
  accentHelp: 'Used for the schedule heading, table header and totals.',
  bodySizeHelp: 'The size of the letter text, in points.',
  blockForm: (context, block, catalogue, readOnly, onChanged) =>
      BankAdviceBlockForm(
        block: block,
        catalogue: catalogue,
        readOnly: readOnly,
        onChanged: onChanged,
      ),
  previewPaper: (context, editor) => BankAdvicePreviewPaper(
    blocks: editor.previewBlocks,
    accent: editor.accentColor,
    bodyFontSize: editor.bodyFontSize,
    unknownPlaceholders: editor.unknownPlaceholders,
    showEmptyHint: editor.blocks.isEmpty,
  ),
  templateSettings: (context, editor, readOnly) =>
      _BankAdviceSettings(editor: editor as BankAdviceTemplateEditorProvider),
);

/// The Template tab's bank-advice switches: the letterhead, and how figures are
/// grouped.
class _BankAdviceSettings extends StatelessWidget {
  final BankAdviceTemplateEditorProvider editor;

  const _BankAdviceSettings({required this.editor});

  /// A segment's label; white in dark mode, where the control's own text
  /// colour would disappear into the thumb.
  Widget _segment(BuildContext context, String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.brightness == Brightness.dark ? Colors.white : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final readOnly = !editor.canSave;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorSwitchTile(
          title: 'Draw a letterhead',
          subtitle:
              'Off by default — these letters print on the company’s own letterhead paper, so drawing one would print a second over it.',
          value: editor.showLetterhead,
          onChanged: readOnly ? null : editor.setShowLetterhead,
        ),
        const SizedBox(height: 10),
        Text('Number format', style: theme.textTheme.bodyMedium),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<String>(
            groupValue: editor.numberFormat,
            children: {
              BankAdviceNumberFormat.southAsian: _segment(
                context,
                'Lakh / Crore',
              ),
              BankAdviceNumberFormat.international: _segment(
                context,
                'Thousands',
              ),
            },
            onValueChanged: (value) {
              if (!readOnly && value != null) editor.setNumberFormat(value);
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${BankAdviceNumberFormat.labelOf(editor.numberFormat)}. How every '
          'figure on the letter is grouped — the bank checks the shape it has '
          'been receiving, so this is worth getting right once.',
          style: theme.textTheme.labelLarge,
        ),
      ],
    );
  }
}
