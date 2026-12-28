import 'package:material_ui/material_ui.dart';

/// Card that groups a title + icon with a list of [InfoRow]s.
///
/// Used for read-only "detail" style displays (e.g. Attendance Settings,
/// Workshift Details) — pass the section's rows as [rows].
class InfoCardDetailed extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final double? fontSizeFactor;
  final List<Widget> rows;
  final EdgeInsetsGeometry? margin;

  const InfoCardDetailed({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.fontSizeFactor,
    required this.rows,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: margin ?? EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: color.withAlpha(40),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.bodySmall?.apply(
                          // fontWeight: FontWeight.bold,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                          fontWeightDelta: 3,
                          fontSizeFactor: fontSizeFactor ?? 1,
                        ),
                      ),
                      if (subtitle != null)...[
                        Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.labelLarge?.apply(
                            fontSizeFactor: fontSizeFactor ?? 1,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            const SizedBox(height: 4),
            ...rows,
          ],
        ),
      ),
    );
  }
}

/// A label/value row for use inside an [InfoCardDetailed].
///
/// When both [label] and a plain-text [value] are given (i.e. [valueWidget]
/// is not used), the label/value column widths are distributed based on
/// their relative text lengths, clamped to a 30/70 split either way, so a
/// short label doesn't waste space and a long value still gets room.
class InfoRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final String? value;
  final Widget? valueWidget;

  /// The space above and below the row; a list of many short rows may take
  /// less.
  final double verticalPadding;

  const InfoRow({
    super.key,
    required this.icon,
    this.iconColor,
    required this.label,
    this.value,
    this.valueWidget,
    this.verticalPadding = 8,
  });

  @override
  Widget build(BuildContext context) {
    int labelFlex = 1;
    int valueFlex = 1;
    if (valueWidget == null && value != null) {
      int totalLength = label.length + value!.length;
      labelFlex = ((1 / (value!.length / totalLength).clamp(0.3, 0.7))*10).floor();
      valueFlex = ((1 / (label.length / totalLength).clamp(0.3, 0.7))*10).floor();
    }

    final Widget row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: Theme.of(context).textTheme.bodyMedium?.fontSize,
          color: iconColor ?? Theme.of(context).textTheme.bodySmall?.color,
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: labelFlex,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        const SizedBox(width: 12),
        valueWidget ??
            Expanded(
              flex: valueFlex,
              child: Align(
                alignment: AlignmentGeometry.centerRight,
                child: Text(
                  value ?? '-',
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
      ],
    );

    // A details page on desktop already has one selection area around it
    // (DetailsSelectionArea); a second one here would cut the row off from it,
    // so a drag across rows would select nothing.
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: SelectionContainer.maybeOf(context) == null
          ? SelectionArea(child: row)
          : row,
    );
  }
}
