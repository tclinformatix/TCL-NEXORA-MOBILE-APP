import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../providers/applicationTemplateProviders/template_editor_base.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'template_block_tile.dart';
import 'template_editor_spec.dart';
import 'template_editor_widgets.dart';
import 'template_style_controls.dart';

/// The tool categories along the top of the editor sheet.
enum EditorTool {
  template('Template', Icons.description_outlined),
  blocks('Blocks', Icons.view_agenda_outlined),
  styling('Styling', Icons.palette_outlined);

  final String label;
  final IconData icon;

  const EditorTool(this.label, this.icon);
}

/// What sits inside the editor's draggable sheet: the tool tabs, pinned to the
/// top of the sheet, and under them the controls of the selected tool.
///
/// Built with the sheet's own scroll controller so one drag does both jobs —
/// scrolls the controls while there is more to see, and resizes the sheet once
/// there is not.
class TemplateEditorSheet extends StatefulWidget {
  final ScrollController scrollController;
  final EditorTool tool;
  final ValueChanged<EditorTool> onToolChanged;

  /// Tapping the grab handle: the screen cycles the sheet's snap points.
  final VoidCallback onHandleTap;
  final bool readOnly;

  /// The document's block forms, names and Template-tab settings.
  final TemplateEditorSpec spec;

  const TemplateEditorSheet({
    super.key,
    required this.spec,
    required this.scrollController,
    required this.tool,
    required this.onToolChanged,
    required this.onHandleTap,
    required this.readOnly,
  });

  /// Room the pinned header takes at the top of the sheet.
  static const double headerHeight = _SheetHeader.height;

  @override
  State<TemplateEditorSheet> createState() => _TemplateEditorSheetState();
}

class _TemplateEditorSheetState extends State<TemplateEditorSheet> {
  /// One anchor per block, so a tile can be scrolled into view after it moves.
  final Map<String, GlobalKey> _anchors = {};

  GlobalKey _anchorFor(String id) => _anchors.putIfAbsent(id, GlobalKey.new);

  @override
  void didUpdateWidget(covariant TemplateEditorSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different tool starts at the top of its own controls. Scrolling sends
    // notifications that rebuild the app bar, which must not happen mid-build.
    if (oldWidget.tool != widget.tool) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final controller = widget.scrollController;
        if (mounted && controller.hasClients && controller.offset != 0) {
          controller.jumpTo(0);
        }
      });
    }
  }

  /// Brings a block's tile into view. A tile that is opening grows for a moment
  /// first, so [afterOpening] waits for it to reach its full size — otherwise
  /// only its header would be brought on screen and the body left below the fold.
  void _scrollTo(String blockId, {bool afterOpening = false}) {
    void scroll() {
      final context = _anchors[blockId]?.currentContext;
      if (!mounted || context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        alignment: 0.02,
      );
    }

    if (afterOpening) {
      Future<void>.delayed(TemplateBlockTile.expandDuration, scroll);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => scroll());
    }
  }

  Future<void> _addBlock(TemplateEditorBase provider) async {
    final types = provider.addableBlockTypes;
    if (types.isEmpty) {
      CustomToast.showToast(
        'Every available block is already in use.',
        type: ToastType.info,
      );
      return;
    }
    final type = await showAppSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => _AddBlockSheet(types: types, spec: widget.spec),
    );
    if (type == null || !mounted) return;
    final id = provider.addBlock(type);
    if (id != null) _scrollTo(id, afterOpening: true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateEditorBase>();
    final theme = Theme.of(context);
    final background =
        theme.bottomSheetTheme.modalBackgroundColor ??
        theme.colorScheme.surface;

    _anchors.removeWhere((id, _) => !provider.blocks.any((b) => b.id == id));

    // Material(
    // color: background,
    // elevation: 12,
    // clipBehavior: Clip.antiAlias,
    // shape: const RoundedRectangleBorder(
    // borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    // ),

    return SafeArea(
      child: CustomScrollView(
        controller: widget.scrollController,
        // Without this a short tool (Styling) could not be dragged at all.
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _SheetHeader(
              tool: widget.tool,
              background: background,
              badges: {
                if (provider.nameError != null) EditorTool.template: '!',
                EditorTool.blocks: '${provider.blocks.length}',
              },
              onToolChanged: widget.onToolChanged,
              onHandleTap: widget.onHandleTap,
            ),
          ),
          ..._content(provider),
          // SliverToBoxAdapter(
          //   child: SizedBox(
          //     height: MediaQuery.viewPaddingOf(context).bottom + 32,
          //   ),
          // ),
        ],
      ),
    );
  }

  List<Widget> _content(TemplateEditorBase provider) {
    switch (widget.tool) {
      case EditorTool.template:
        return [
          SliverToBoxAdapter(
            child: _TemplateTab(
              key: ValueKey('template-tab-${provider.savedName}'),
              spec: widget.spec,
              readOnly: widget.readOnly,
            ),
          ),
        ];
      case EditorTool.blocks:
        return _blocksContent(provider);
      case EditorTool.styling:
        return [
          SliverToBoxAdapter(
            child: _StylingTab(spec: widget.spec, readOnly: widget.readOnly),
          ),
        ];
    }
  }

  List<Widget> _blocksContent(TemplateEditorBase provider) {
    final blocks = provider.blocks;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  blocks.isEmpty
                      ? 'No blocks'
                      : '${blocks.length} block${blocks.length == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (!widget.readOnly)
                FilledButton.tonalIcon(
                  onPressed: () => _addBlock(provider),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add block'),
                ),
            ],
          ),
        ),
      ),
      if (blocks.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              widget.readOnly
                  ? 'This template has no blocks.'
                  : 'No blocks yet — add one to start building the document.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        SliverReorderableList(
          itemCount: blocks.length,
          onReorderItem: provider.reorderBlocks,
          findChildIndexCallback: (key) {
            if (key is! ValueKey<String>) return null;
            final index = blocks.indexWhere((b) => b.id == key.value);
            return index < 0 ? null : index;
          },
          proxyDecorator: (child, index, animation) => AnimatedBuilder(
            animation: animation,
            builder: (context, child) => Material(
              color: Colors.transparent,
              elevation: Curves.easeOut.transform(animation.value) * 8,
              shadowColor: Colors.black54,
              child: child,
            ),
            child: child,
          ),
          itemBuilder: (context, index) {
            final block = blocks[index];
            return TemplateBlockTile(
              key: ValueKey(block.id),
              anchorKey: _anchorFor(block.id),
              block: block,
              index: index,
              total: blocks.length,
              expanded: provider.expandedBlockId == block.id,
              readOnly: widget.readOnly,
              catalogue: provider.catalogue,
              spec: widget.spec,
              onToggle: () {
                provider.toggleExpanded(block.id);
                if (provider.expandedBlockId == block.id) {
                  _scrollTo(block.id, afterOpening: true);
                }
              },
              onMoveUp: provider.canMoveBlock(block.id, -1)
                  ? () {
                      provider.moveBlock(block.id, -1);
                      _scrollTo(block.id);
                    }
                  : null,
              onMoveDown: provider.canMoveBlock(block.id, 1)
                  ? () {
                      provider.moveBlock(block.id, 1);
                      _scrollTo(block.id);
                    }
                  : null,
              onRemove: () => provider.removeBlock(block.id),
              onFieldChanged: (key, value, {bool typing = false}) => provider
                  .updateBlockField(block.id, key, value, typing: typing),
            );
          },
        ),
    ];
  }
}

// ── pinned header: grab handle + tool tabs ──────────────────────────────────

class _SheetHeader extends SliverPersistentHeaderDelegate {
  static const double height = 77;

  final EditorTool tool;
  final Color background;
  final Map<EditorTool, String> badges;
  final ValueChanged<EditorTool> onToolChanged;
  final VoidCallback onHandleTap;

  const _SheetHeader({
    required this.tool,
    required this.background,
    required this.badges,
    required this.onToolChanged,
    required this.onHandleTap,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  bool shouldRebuild(covariant _SheetHeader old) =>
      old.tool != tool ||
      old.background != background ||
      old.badges.length != badges.length ||
      badges.entries.any((e) => old.badges[e.key] != e.value);

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: Color.alphaBlend(Colors.blueGrey.withAlpha(40), background),
      child: Column(
        children: [
          const Divider(height: 1),
          Semantics(
            button: true,
            label: 'Resize editor panel',
            child: InkWell(
              onTap: onHandleTap,
              child: SizedBox(
                height: 24,
                width: double.infinity,
                child: Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 51,
            child: Row(
              children: [
                for (final entry in EditorTool.values)
                  Expanded(
                    child: _ToolTab(
                      tool: entry,
                      selected: entry == tool,
                      badge: badges[entry],
                      onTap: () => onToolChanged(entry),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _ToolTab extends StatelessWidget {
  final EditorTool tool;
  final bool selected;
  final String? badge;
  final VoidCallback onTap;

  const _ToolTab({
    required this.tool,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? AppTheme.primaryColor
        : theme.textTheme.labelLarge?.color;
    return Semantics(
      button: true,
      selected: selected,
      label: tool.label,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Center(
              // A third of a narrow phone is not much: scale the content down
              // rather than let a long label or a badge overflow.
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tool.icon,
                        size: theme.textTheme.bodyLarge?.fontSize,
                        color: color,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tool.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: color,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: badge == '!'
                                ? AppTheme.dangerColor
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badge!,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: badge == '!' ? Colors.white : null,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 3,
              width: selected ? 56 : 0,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── tool: Template ──────────────────────────────────────────────────────────

class _TemplateTab extends StatefulWidget {
  final TemplateEditorSpec spec;
  final bool readOnly;

  const _TemplateTab({super.key, required this.spec, required this.readOnly});

  @override
  State<_TemplateTab> createState() => _TemplateTabState();
}

class _TemplateTabState extends State<_TemplateTab> {
  late final TextEditingController _name;
  late final TextEditingController _description;

  @override
  void initState() {
    super.initState();
    final provider = context.read<TemplateEditorBase>();
    _name = TextEditingController(text: provider.name);
    _description = TextEditingController(text: provider.description);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateEditorBase>();
    final readOnly = widget.readOnly;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextFormField(
            label: 'Name',
            isRequired: true,
            controller: _name,
            hint: widget.spec.nameHint,
            enabled: !readOnly,
            errorText: provider.nameError,
            onChanged: (value) => provider.setName(value ?? ''),
          ),
          const SizedBox(height: 14),
          CustomTextFormField(
            label: 'Description',
            controller: _description,
            enabled: !readOnly,
            minLines: 2,
            maxLines: 4,
            textInputType: TextInputType.multiline,
            onChanged: (value) => provider.setDescription(value ?? ''),
          ),
          const SizedBox(height: 6),
          EditorSwitchTile(
            title: 'Active',
            subtitle: 'Only active templates can be picked.',
            value: provider.isActive,
            onChanged: readOnly ? null : provider.setActive,
          ),
          ?widget.spec.templateSettings?.call(context, provider, readOnly),
        ],
      ),
    );
  }
}

// ── tool: Styling ───────────────────────────────────────────────────────────

class _StylingTab extends StatelessWidget {
  final TemplateEditorSpec spec;
  final bool readOnly;

  const _StylingTab({required this.spec, required this.readOnly});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateEditorBase>();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Accent colour', style: theme.textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(spec.accentHelp, style: theme.textTheme.labelLarge),
          const SizedBox(height: 12),
          AccentColorTiles(
            selectedHex: provider.accentColorHex,
            enabled: !readOnly,
            onChanged: provider.setAccentColor,
          ),
          const SizedBox(height: 24),
          Text('Body text size', style: theme.textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(spec.bodySizeHelp, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          BodyFontSizeSlider(
            value: provider.bodyFontSize,
            enabled: !readOnly,
            onChanged: provider.setBodyFontSize,
          ),
        ],
      ),
    );
  }
}

// ── add block ───────────────────────────────────────────────────────────────

class _AddBlockSheet extends StatelessWidget {
  final List<String> types;
  final TemplateEditorSpec spec;

  const _AddBlockSheet({required this.types, required this.spec});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: ModalHeaderSliverAppBar(
                icon: Icons.add_box_outlined,
                title: 'Add block',
                onClose: () => Navigator.pop(context),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              sliver: SliverList.builder(
                itemCount: types.length,
                itemBuilder: (context, index) {
                  final type = types[index];
                  return ListTile(
                    leading: Icon(
                      spec.blockIcon(type),
                      color: AppTheme.primaryColor,
                    ),
                    title: Text(spec.blockLabel(type)),
                    onTap: () => Navigator.pop(context, type),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
