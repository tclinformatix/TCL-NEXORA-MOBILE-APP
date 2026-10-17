import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_auto_size_text/flutter_auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../providers/applicationTemplateProviders/template_editor_provider.dart';
import '../../repositories/applicationTemplateRepositories/application_template_repository.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import 'utils/template_editor_sheet.dart';
import 'utils/template_preview_paper.dart';
import 'utils/template_preview_viewport.dart';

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
/// it is made.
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
    return ChangeNotifierProvider(
      create: (context) => TemplateEditorProvider(
        repository: context.read<ApplicationTemplateRepository>(),
        module: args.module,
        companyId: args.companyId,
        catalogue: args.catalogue,
        template: args.template,
        canSave: args.canSave,
      ),
      child: _EditorView(startOnTemplateTab: args.template == null),
    );
  }
}

class _EditorView extends StatefulWidget {
  final bool startOnTemplateTab;

  const _EditorView({required this.startOnTemplateTab});

  @override
  State<_EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends State<_EditorView> {
  /// The sheet's three resting heights, as a fraction of the screen under the
  /// app bar: peeking (just the tabs), the default split, and tall.
  ///
  /// The peek is scaled by the pixel ratio (tuned at 2.875) so the tab strip
  /// keeps roughly the same physical height on denser or coarser screens.
  double get _peekSize =>
      0.15 * (MediaQuery.devicePixelRatioOf(context)/2.875);
  static const double _defaultSize = 0.45;
  static const double _expandedSize = 0.85;

  /// Where the panel is lifted to when the keyboard opens, so the field being
  /// typed in has room without the preview disappearing altogether.
  static const double _keyboardSize = 0.65;

  final DraggableScrollableController _sheet = DraggableScrollableController();
  final ValueNotifier<double> _extent = ValueNotifier(_defaultSize);
  late EditorTool _tool = widget.startOnTemplateTab
      ? EditorTool.template
      : EditorTool.blocks;
  bool _keyboardWasOpen = false;

  @override
  void dispose() {
    _sheet.dispose();
    _extent.dispose();
    super.dispose();
  }

  // ── sheet ─────────────────────────────────────────────────────────────────

  void _onExtentChanged(double value) {
    // A notification can arrive while the sheet is laying out, when a rebuild
    // of the preview must wait for the frame to finish.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _extent.value = value;
      });
    } else {
      _extent.value = value;
    }
  }

  Future<void> _animateSheetTo(double size) async {
    if (!_sheet.isAttached) return;
    await _sheet.animateTo(
      size,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// Tapping the grab handle steps through the snap points.
  void _cycleSheet() {
    final size = _sheet.isAttached ? _sheet.size : _extent.value;
    if (size < (_peekSize + _defaultSize) / 2) {
      _animateSheetTo(_defaultSize);
    } else if (size < (_defaultSize + _expandedSize) / 2) {
      _animateSheetTo(_expandedSize);
    } else {
      _animateSheetTo(_peekSize);
    }
  }

  void _selectTool(EditorTool tool) {
    if (tool == _tool) {
      // Tapping the tool you are on while the panel is tucked away opens it.
      if (_extent.value < _defaultSize - 0.05) _animateSheetTo(_defaultSize);
      return;
    }
    setState(() => _tool = tool);
    if (_extent.value < _defaultSize - 0.05) _animateSheetTo(_defaultSize);
  }

  /// A text field lives in the sheet, and the keyboard takes most of the
  /// screen: lift the panel so the field being typed in has room.
  void _liftSheetForKeyboard() {
    final open = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (open && !_keyboardWasOpen && _extent.value < _keyboardSize - 0.05) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _animateSheetTo(_keyboardSize);
      });
    }
    _keyboardWasOpen = open;
  }

  // ── actions ───────────────────────────────────────────────────────────────

  Future<void> _save() async {
    final provider = context.read<TemplateEditorProvider>();
    final saved = await provider.save();
    if (!mounted) return;
    if (saved != null) {
      Navigator.pop(context, true);
    } else if (provider.nameError != null) {
      // The name lives on the Template tab; take the user to it.
      setState(() => _tool = EditorTool.template);
      if (_extent.value < _defaultSize - 0.05) _animateSheetTo(_defaultSize);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.warning_amber_rounded,
        primaryColor: Colors.orange,
        title: 'Discard changes?',
        subtitle: 'Your unsaved changes to this template will be lost.',
        isIrreversible: false,
        confirmLabel: 'Discard',
        confirmIcon: Icons.delete_outline_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateEditorProvider>();
    _liftSheetForKeyboard();

    return PopScope(
      canPop: !provider.isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: _buildAppBar(context, provider),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            // The pinned tabs must always fit in the peeking sheet, however
            // short the screen is (landscape).
            final minSize = math
                .max(
                  _peekSize,
                  (TemplateEditorSheet.headerHeight + 12) / height,
                )
                .clamp(0.0, _defaultSize - 0.05);

            return Stack(
              children: [
                // The viewport takes whatever the sheet leaves free, so the
                // document is always fully visible above it.
                Positioned.fill(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _extent,
                    builder: (context, extent, child) => Padding(
                      padding: EdgeInsets.only(bottom: extent * height),
                      child: child,
                    ),
                    child: const _PreviewPane(),
                  ),
                ),
                NotificationListener<DraggableScrollableNotification>(
                  onNotification: (notification) {
                    _onExtentChanged(notification.extent);
                    return false;
                  },
                  child: DraggableScrollableSheet(
                    controller: _sheet,
                    initialChildSize: _defaultSize,
                    minChildSize: minSize,
                    maxChildSize: _expandedSize,
                    snap: true,
                    snapSizes: const [_defaultSize],
                    builder: (context, scrollController) => TemplateEditorSheet(
                      scrollController: scrollController,
                      tool: _tool,
                      onToolChanged: _selectTool,
                      onHandleTap: _cycleSheet,
                      readOnly: !provider.canSave,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    TemplateEditorProvider provider,
  ) {
    final theme = Theme.of(context);
    final count = provider.blocks.length;
    return AppBar(
      elevation: 8,
      shadowColor: Colors.black54,
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AutoSizeText(
            provider.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
          Text.rich(
            TextSpan(
              style: theme.textTheme.labelLarge,
              children: [
                TextSpan(text: '$count block${count == 1 ? '' : 's'}'),
                if (!provider.canSave)
                  const TextSpan(text: ' · view only')
                else if (provider.isDirty)
                  TextSpan(
                    text: ' · unsaved changes',
                    style: TextStyle(
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      actions: [
        if (!provider.isNew)
          IconButton(
            tooltip: provider.isDirty
                ? 'Sample PDF (the last saved version)'
                : 'Sample PDF',
            onPressed: provider.openSamplePdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        if (provider.canSave)
          Padding(
            padding: const EdgeInsets.only(right: 8, left: 4),
            child: provider.saving
                ? const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  )
                : IconButton(
                    onPressed: _save,
                    icon: const Icon(Icons.save_rounded),
                    tooltip: provider.isNew ? 'Create' : 'Save',
                  ),
          ),
      ],
    );
  }
}

/// The document, drawn from the editor provider's current draft.
class _PreviewPane extends StatelessWidget {
  const _PreviewPane();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateEditorProvider>();
    return TemplatePreviewViewport(
      loading: provider.previewLoading,
      error: provider.previewError,
      page: TemplatePreviewPaper(
        blocks: provider.previewBlocks,
        accent: provider.accentColor,
        bodyFontSize: provider.bodyFontSize,
        unknownPlaceholders: provider.unknownPlaceholders,
        showEmptyHint: provider.blocks.isEmpty,
      ),
    );
  }
}
