import 'package:material_ui/material_ui.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';

/// What the card's menu can ask for.
enum TemplateCardAction { samplePdf, makeDefault, duplicate, delete }

/// One template in a company's list: name, block count, Default / Active
/// chips, description, and an Edit / View button, with the menu of actions the
/// user may take. Shared by the application templates and the bank advice
/// templates; the caller decides what each [TemplateCardAction] does.
class TemplateListCard extends StatelessWidget {
  final String name;
  final String description;
  final int blockCount;
  final String accentColor;
  final bool isDefault;
  final bool isActive;
  final bool busy;
  final bool canUpdate;
  final bool canCreate;
  final bool canDelete;

  /// More chips after Default / Active (a bank advice's number format).
  final List<Widget> extraChips;
  final VoidCallback onOpen;
  final ValueChanged<TemplateCardAction> onAction;

  const TemplateListCard({
    super.key,
    required this.name,
    required this.description,
    required this.blockCount,
    required this.accentColor,
    required this.isDefault,
    required this.isActive,
    required this.busy,
    required this.canUpdate,
    required this.canCreate,
    required this.canDelete,
    required this.onOpen,
    required this.onAction,
    this.extraChips = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = parseHexColor(accentColor) ?? AppTheme.primaryColor;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (busy) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.description_outlined, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '$blockCount block${blockCount == 1 ? '' : 's'}',
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<TemplateCardAction>(
                      enabled: !busy,
                      tooltip: 'Template actions',
                      onSelected: onAction,
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: TemplateCardAction.samplePdf,
                          child: _MenuRow(
                            Icons.picture_as_pdf_outlined,
                            'Sample PDF',
                          ),
                        ),
                        if (canUpdate && !isDefault && isActive)
                          const PopupMenuItem(
                            value: TemplateCardAction.makeDefault,
                            child: _MenuRow(
                              Icons.star_outline_rounded,
                              'Make default',
                            ),
                          ),
                        if (canCreate)
                          const PopupMenuItem(
                            value: TemplateCardAction.duplicate,
                            child: _MenuRow(Icons.copy_rounded, 'Duplicate'),
                          ),
                        if (canDelete)
                          const PopupMenuItem(
                            value: TemplateCardAction.delete,
                            child: _MenuRow(
                              Icons.delete_outline_rounded,
                              'Delete',
                              color: AppTheme.dangerColor,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (isDefault)
                      const GenericChip(
                        label: 'Default',
                        color: AppTheme.primaryColor,
                      ),
                    GenericChip(
                      label: isActive ? 'Active' : 'Inactive',
                      color: isActive ? Colors.green : Colors.grey,
                    ),
                    ...extraChips,
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    description.isEmpty ? 'No description.' : description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onOpen,
                    icon: Icon(
                      canUpdate
                          ? Icons.edit_outlined
                          : Icons.visibility_outlined,
                    ),
                    label: Text(canUpdate ? 'Edit Template' : 'View Template'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _MenuRow(this.icon, this.label, {this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Text(label, style: color == null ? null : TextStyle(color: color)),
      ],
    );
  }
}
