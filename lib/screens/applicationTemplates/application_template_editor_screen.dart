import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../providers/applicationTemplateProviders/template_editor_base.dart';
import '../../providers/applicationTemplateProviders/template_editor_provider.dart';
import '../../repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'template_editor_view.dart';
import 'utils/template_block_form.dart';
import 'utils/template_block_meta.dart';
import 'utils/template_editor_spec.dart';
import 'utils/template_editor_widgets.dart';
import 'utils/template_preview_paper.dart';

/// What the editor route needs. Handed over by the template list, which has
/// already loaded the catalogue and knows which permissions the user holds.
class ApplicationTemplateEditorArgs {
  final ApplicationTemplateModuleConfig module;
  final int companyId;

  /// The template being edited; null to create one.
  final ApplicationTemplateModel? template;
  final TemplateCatalogue catalogue;

  /// Whether the user may save (update for an existing template, create for a
  /// new one). Without it the editor is a viewer.
  final bool canSave;

  const ApplicationTemplateEditorArgs({
    required this.module,
    required this.companyId,
    required this.catalogue,
    required this.canSave,
    this.template,
  });
}

/// Create or edit an application template, with the document drawn above and
/// the controls below — both on screen at once, so every change can be seen as
/// it is made. The editor itself is [TemplateEditorView], shared with the bank
/// advice editor; this screen hands it the application letter's blocks, forms
/// and paper.
///
/// Pops with `true` once something was saved, so the list can refresh.
///
/// Route-scoped provider (see `ReportCatalogueScreen` for the same shape): each
/// visit owns its draft, and a back-press discards it.
class ApplicationTemplateEditorScreen extends StatelessWidget {
  final ApplicationTemplateEditorArgs args;

  const ApplicationTemplateEditorScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TemplateEditorBase>(
      create: (context) => TemplateEditorProvider(
        repository: context.read<ApplicationTemplateRepository>(),
        module: args.module,
        companyId: args.companyId,
        catalogue: args.catalogue,
        template: args.template,
        canSave: args.canSave,
      ),
      child: TemplateEditorView(
        spec: applicationTemplateEditorSpec(args.module),
        startOnTemplateTab: args.template == null,
      ),
    );
  }
}

/// The application letter as the shared editor draws it.
TemplateEditorSpec applicationTemplateEditorSpec(
  ApplicationTemplateModuleConfig module,
) {
  return TemplateEditorSpec(
    blockLabel: blockLabel,
    blockIcon: blockIcon,
    blockSummary: applicationBlockSummary,
    nameHint: 'e.g. Standard ${module.noun} Application',
    blockForm: (context, block, catalogue, readOnly, onChanged) =>
        TemplateBlockForm(
          block: block,
          catalogue: catalogue,
          readOnly: readOnly,
          onChanged: onChanged,
        ),
    previewPaper: (context, editor) => TemplatePreviewPaper(
      blocks: editor.previewBlocks,
      accent: editor.accentColor,
      bodyFontSize: editor.bodyFontSize,
      unknownPlaceholders: editor.unknownPlaceholders,
      showEmptyHint: editor.blocks.isEmpty,
    ),
    templateSettings: (context, editor, readOnly) {
      final provider = editor as TemplateEditorProvider;
      return Column(
        children: [
          EditorSwitchTile(
            title: 'Company logo',
            value: provider.showCompanyLogo,
            onChanged: readOnly ? null : provider.setShowCompanyLogo,
          ),
          EditorSwitchTile(
            title: 'Letterhead',
            value: provider.showLetterhead,
            onChanged: readOnly ? null : provider.setShowLetterhead,
          ),
        ],
      );
    },
  );
}
