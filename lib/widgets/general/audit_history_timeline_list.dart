import 'dart:convert';

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/audit_history_models.dart';
import '../../theme/app_status_colors.dart';
import 'action_log_widgets.dart';
import 'text_item_display_widgets.dart';
import 'timeline_entry.dart';

/// Normalized view-model for a single audit history entry, so
/// [AuditHistoryTimelineList] can render both the cascading-endpoint
/// (`AuditHistoryEntry`) and per-record (`AuditHistoryByIdEntry`) API shapes
/// through one shared design.
class AuditHistoryTimelineItem {
  final ActionType actionType;
  final String? timeLabel;
  final String? performedBy;
  final String? ipAddress;
  final String? summary;
  final List<AuditHistoryChange> changesMade;
  final int changesCount;

  const AuditHistoryTimelineItem({
    required this.actionType,
    required this.timeLabel,
    required this.performedBy,
    required this.ipAddress,
    required this.summary,
    required this.changesMade,
    required this.changesCount,
  });

  factory AuditHistoryTimelineItem.fromEntry(AuditHistoryEntry e) {
    final parsedTime = DateFormat('HH:mm:ss').tryParse(e.time ?? '');
    return AuditHistoryTimelineItem(
      actionType: resolveActionType(e.actionType ?? e.action ?? ''),
      timeLabel: parsedTime != null ? DateFormat('h:mm:ss a').format(parsedTime) : null,
      performedBy: e.performedBy,
      ipAddress: e.ipAddress,
      summary: e.summary,
      changesMade: e.changesMade,
      changesCount: e.changesCount ?? e.changesMade.length,
    );
  }

  factory AuditHistoryTimelineItem.fromByIdEntry(AuditHistoryByIdEntry e) {
    return AuditHistoryTimelineItem(
      actionType: resolveActionType(e.actionType ?? e.action ?? ''),
      timeLabel: e.timestamp != null ? DateFormat('dd MMM yyyy, h:mm:ss a').format(e.timestamp!) : null,
      performedBy: e.performedBy,
      ipAddress: e.ipAddress,
      summary: (e.summary?.isNotEmpty ?? false) ? e.summary : e.description,
      changesMade: e.changesMade,
      changesCount: e.changesCount ?? e.changesMade.length,
    );
  }
}

/// Shared list rendering for audit history entries, used by both
/// [AuditHistoryModal] (cascading endpoint convention) and
/// [AuditHistoryByIdModal] (per-record). Tweak the entry design here once
/// for both modals.
class AuditHistoryTimelineList extends StatelessWidget {
  final List<AuditHistoryTimelineItem> items;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;

  const AuditHistoryTimelineList({
    super.key,
    required this.items,
    this.padding = EdgeInsets.zero,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: physics,
      padding: padding,
      itemCount: items.length,
      itemBuilder: (context, i) => _AuditHistoryTimelineTile(
        item: items[i],
        isLast: i == items.length - 1,
      ),
    );
  }
}

/// The field-level changes of one audit entry: field, old value and new value,
/// in a tinted box with a divider between changes. Shared so that any list of
/// changes reads the same as the audit history.
class AuditHistoryChangesTable extends StatefulWidget {
  final List<AuditHistoryChange> changes;

  const AuditHistoryChangesTable({super.key, required this.changes});

  @override
  State<AuditHistoryChangesTable> createState() =>
      _AuditHistoryChangesTableState();
}

class _AuditHistoryChangesTableState extends State<AuditHistoryChangesTable> {
  /// Values already looked at: indented JSON, or null when not an object, a
  /// list or a literal. Kept so that a rebuild does not decode them again.
  final Map<String, String?> _prettyValues = {};

  String? _prettyJson(String value) => _prettyValues.putIfAbsent(value, () {
    try {
      final decoded = jsonDecode(value);
      if (decoded is String || decoded is num) return null;
      return const JsonEncoder.withIndent('   ').convert(decoded);
    } on FormatException {
      return null;
    }
  });

  Widget _valueDisplay({
    required String label,
    required String unformattedValue,
    required TextStyle labelStyle,
    required TextStyle valueStyle,
  }) {
    final formattedValue = _prettyJson(unformattedValue);
    if (formattedValue != null) {
      return LabelValueText(
        label: '$label: ',
        textStyle: labelStyle.copyWith(
          color: labelStyle.color?.withAlpha(180),
        ),
        labelFontSize: labelStyle.fontSize,
        widgetValue: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            color: context.statusColors.fill(StatusTone.info)
          ),
          child: Text(
            formattedValue,
            style: GoogleFonts.jetBrainsMono(
              fontSize: valueStyle.fontSize! - 1,
              color: valueStyle.color,
              fontWeight: FontWeight.w600
            ),
          ),
        ),
      );
    }
    return TitleValueText(
      title: '$label: ',
      value: unformattedValue,
      style: labelStyle,
      valueStyle: valueStyle,
    );
  }

  Widget _changeItem(BuildContext context, AuditHistoryChange c) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final labelStyle = textTheme.bodyMedium?.copyWith(fontSize: textTheme.labelLarge?.fontSize);
    final valueStyle = textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold);
    final fieldName = c.fieldName ?? c.field ?? 'N/A';
    final oldValue = c.oldValue != null && c.oldValue?.isNotEmpty == true ? c.oldValue! : 'N/A';
    final newValue = c.newValue != null && c.newValue?.isNotEmpty == true ? c.newValue! : 'N/A';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleValueText(
            title: 'Field: ',
            value: fieldName,
            style: labelStyle,
            valueStyle: valueStyle,
          ),
          const SizedBox(width: 10),
          _valueDisplay(
            label: 'Old Value',
            unformattedValue: oldValue,
            labelStyle: labelStyle!,
            valueStyle: valueStyle!.copyWith(
              color: context.statusColors.text(StatusTone.danger),
            ),
          ),
          const SizedBox(width: 10),
          _valueDisplay(
            label: 'New Value',
            unformattedValue: newValue,
            labelStyle: labelStyle,
            valueStyle: valueStyle.copyWith(
              color: context.statusColors.text(StatusTone.success),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final changes = widget.changes;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: ShapeDecoration(
        color: context.statusColors.fill(StatusTone.neutral),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: changes.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('No field-level changes', style: Theme.of(context).textTheme.labelLarge),
            )
          : ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: changes.length,
              itemBuilder: (context, index) => _changeItem(context, changes[index]),
              separatorBuilder: (context, index) => const Divider(height: 16),
            ),
    );
  }
}

class _AuditHistoryTimelineTile extends StatelessWidget {
  final AuditHistoryTimelineItem item;
  final bool isLast;

  const _AuditHistoryTimelineTile({required this.item, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final accent = palette.text(resolveActionTone(item.actionType));
    final textTheme = Theme.of(context).textTheme;
    return TimelineEntry(
      nodeSize: 18,
      connectorThickness: 2,
      isLastEntry: isLast,
      color: palette.text(StatusTone.neutral),
      expandedColor: accent,
      backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
      title: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ActionBadge(type: item.actionType),
          if (item.timeLabel != null) ...[
            const SizedBox(width: 6),
            Text(item.timeLabel!, style: textTheme.labelLarge),
          ],
        ],
      ),
      subtitle: item.performedBy != null || item.ipAddress != null
          ? Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (item.performedBy != null) ...[
                  IconLeadingRow(
                    icon: Icons.person,
                    iconSize: textTheme.bodySmall?.fontSize,
                    child: TitleValueText(
                      title: 'Performed by: ',
                      value: item.performedBy,
                      style: textTheme.labelLarge,
                    ),
                  ),
                ],
                if (item.ipAddress != null) ...[
                  IconLeadingRow(
                    icon: Icons.language,
                    iconSize: textTheme.bodySmall?.fontSize,
                    child: TitleValueText(
                      title: 'IP Address: ',
                      value: item.ipAddress,
                      style: textTheme.labelLarge,
                    ),
                  ),
                ],
              ],
            )
          : null,
      titleTrailing: CountBadge(type: CountType.field, count: item.changesCount),
      body: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((item.summary ?? '').isNotEmpty) ...[
              Text(item.summary!, style: textTheme.labelLarge),
              const SizedBox(height: 6),
            ],
            AuditHistoryChangesTable(changes: item.changesMade),
          ],
        ),
      ),
    );
  }
}
