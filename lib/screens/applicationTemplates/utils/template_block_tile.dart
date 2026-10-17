import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../models/applicationTemplates/template_block_models.dart';
import '../../../theme/app_theme.dart';
import 'template_block_form.dart';
import 'template_block_meta.dart';

/// One block in the editor's reorderable list.
///
/// The header is the whole tap target: it opens and closes the body, and its
/// trailing arrow says which. The six-dot handle on the left starts a drag
/// (the list must be a `SliverReorderableList` with default handles off); the
/// body offers Move up / Move down for anyone who would rather tap than drag.
class TemplateBlockTile extends StatelessWidget {
  /// How long the body takes to open or close.
  static const Duration expandDuration = Duration(milliseconds: 200);

  final DraftBlock block;
  final int index;
  final int total;
  final bool expanded;
  final bool readOnly;
  final TemplateCatalogue catalogue;
  final VoidCallback onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;
  final void Function(String key, dynamic value, {bool typing}) onFieldChanged;

  /// Lets the list scroll this tile into view after it moves.
  final GlobalKey? anchorKey;

  const TemplateBlockTile({
    super.key,
    required this.block,
    required this.index,
    required this.total,
    required this.expanded,
    required this.readOnly,
    required this.catalogue,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onFieldChanged,
    this.anchorKey,
  });

  /// A line of the block's own text, so two blocks of one type (two notes) can
  /// be told apart while collapsed.
  String? get _summary {
    final field = kPlaceholderFields[block.type];
    if (field == null) {
      return block.type == 'applicant_signature' ? block.text('label') : null;
    }
    final line = block
        .text(field)
        .split('\n')
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');
    return line.isEmpty ? null : line;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = _summary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Card(
        key: anchorKey,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
                child: Row(
                  children: [
                    if (readOnly)
                      const SizedBox(width: 12)
                    else
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          child: Icon(Icons.drag_indicator_rounded, size: 22),
                        ),
                      ),
                    Icon(
                      blockIcon(block.type),
                      size: 20,
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            blockLabel(block.type),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (summary != null && !expanded)
                            Text(
                              summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium,
                            ),
                        ],
                      ),
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${index + 1}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: expandDuration,
                      child: const Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: expandDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: expanded
                  ? _Body(
                      block: block,
                      catalogue: catalogue,
                      readOnly: readOnly,
                      onMoveUp: onMoveUp,
                      onMoveDown: onMoveDown,
                      onRemove: onRemove,
                      onFieldChanged: onFieldChanged,
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final DraftBlock block;
  final TemplateCatalogue catalogue;
  final bool readOnly;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;
  final void Function(String key, dynamic value, {bool typing}) onFieldChanged;

  const _Body({
    required this.block,
    required this.catalogue,
    required this.readOnly,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onFieldChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: TemplateBlockForm(
            block: block,
            catalogue: catalogue,
            readOnly: readOnly,
            onChanged: onFieldChanged,
          ),
        ),
        if (!readOnly) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: onMoveUp,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  label: const Text('Move up'),
                ),
                TextButton.icon(
                  onPressed: onMoveDown,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                  label: const Text('Move down'),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Remove block',
                  onPressed: onRemove,
                  color: AppTheme.dangerColor,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
