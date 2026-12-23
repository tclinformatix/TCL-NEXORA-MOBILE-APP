import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';

/// Compact metric tile used by the attendance analytics modal and the employee
/// period (weekly/monthly) report body.
class AnalyticsKpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final Color color;
  final bool showLeftBorder;
  final bool showBorder;
  final bool isSelected;
  final VoidCallback? onTap;

  const AnalyticsKpiTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    required this.color,
    this.showLeftBorder = false,
    this.showBorder = false,
    this.isSelected = false,
    this.onTap,
  });

  Widget buildMainBody(BuildContext context, double borderRadius) {
    // [color] is the tile's hue; text and icon use its readable shade.
    final ink = context.statusColors.readable(color);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        decoration: BoxDecoration(
          border: showBorder
              ? Border.all(color: color.withAlpha(isSelected ? 190 : 90), width: isSelected ? 2 : 1)
              : showLeftBorder
              ? Border(
                  left: BorderSide(color: color, width: isSelected ? 7 : 4),
                )
              : null,
          borderRadius: BorderRadius.circular(borderRadius),
          color: Theme.of(context).brightness == Brightness.dark
              ? color.withAlpha(isSelected ? 38 : 20)
              : color.withAlpha(isSelected ? 24 : 12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Container(
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    color: color.withAlpha(40),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Icon(icon, size: 17, color: ink),
                ),
              ],
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
            if (detail != null && detail!.isNotEmpty) ...[
              Text(
                detail!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const borderRadius = 14.0;

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: buildMainBody(context, borderRadius),
      );
    } else {
      return buildMainBody(context, borderRadius);
    }
  }
}
