import 'package:flutter/material.dart';

/// Compact metric tile used by the attendance analytics modal and the employee
/// period (weekly/monthly) report body.
class AnalyticsKpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool showLeftBorder;
  final bool isSelected;
  final VoidCallback? onTap;

  const AnalyticsKpiTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.showLeftBorder = false,
    this.isSelected = false,
    this.onTap,
  });

  Widget buildMainBody(BuildContext context, double borderRadius) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        decoration: BoxDecoration(
          border: showLeftBorder
              ? Border(
                  left: BorderSide(color: color, width: isSelected ? 7 : 4),
                )
              : null,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.blueGrey.withAlpha(40)
              : Theme.of(context).cardColor.withAlpha(160),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withAlpha(40),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: Icon(icon, size: 18, color: color),
                ),
              ],
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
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
