import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';

class OutlinedInfoCard extends StatelessWidget {
  final IconData? icon;
  final String? title;
  final String? message;
  final Widget? child;
  final Color? color;
  final bool? isExpanded;

  const OutlinedInfoCard({super.key, this.icon, this.title, this.message, this.child, this.color, this.isExpanded});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: isExpanded == true ? double.infinity : null,
      margin: const EdgeInsetsGeometry.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          side: BorderSide(color: color ?? AppTheme.primaryColor),
          borderRadius: BorderRadius.circular(10),
        ),
        color: color == null ? AppTheme.primaryColor.withAlpha(40) : color?.withAlpha(40),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null)...[
            Icon(icon, color: color ?? AppTheme.primaryColor),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: child ?? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null)...[
                  Text(
                    title!,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: color ?? AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                if (message != null)...[
                  Text(
                    message!,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: color ?? AppTheme.primaryColor,
                    ),
                  ),
                ]
              ],
            ),
          )
        ],
      ),
    );
  }
}


class OutlinedErrorCard extends StatelessWidget {
  final IconData? icon;
  final String? title;
  final String? message;
  final Widget? child;
  final bool? isExpanded;

  const OutlinedErrorCard({super.key, this.icon, this.title, this.message, this.child, this.isExpanded});

  @override
  Widget build(BuildContext context) {
    const borderColor = AppTheme.dangerColorActive;
    final color = Theme.of(context).brightness == Brightness.dark ? AppTheme.dangerColor : borderColor;

    return Container(
      width: isExpanded == true ? double.infinity : null,
      margin: const EdgeInsetsGeometry.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          side: const BorderSide(color: AppTheme.dangerColorActive),
          borderRadius: BorderRadius.circular(10),
        ),
        color: color.withAlpha(40)
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null)...[
            Icon(icon, color: color),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: child ?? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null)...[
                  Text(
                    title!,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                if (message != null)...[
                  Text(
                    message!,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: color,
                    ),
                  ),
                ]
              ],
            ),
          ),
        ],
      ),
    );
  }
}
