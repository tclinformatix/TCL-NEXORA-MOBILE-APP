import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final double? minHeight;
  final Color? backgroundColor;
  final Color? titleColor;
  final bool hasOutline;
  final double? elevation;

  const SectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.minHeight,
    this.backgroundColor,
    this.titleColor,
    this.hasOutline = true,
    this.elevation,
  });

  @override
  Widget build(BuildContext context) {
    final accent = titleColor ?? AppTheme.primaryColor;
    return Card(
      elevation: elevation ?? 0,
      margin: EdgeInsets.zero,
      color: backgroundColor ?? Theme.of(context).cardTheme.color,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
        side: hasOutline ? BorderSide(color: Theme.of(context).dividerColor) : BorderSide.none,
      ),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight ?? 100),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}