import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';

class OutlinedInfoCard extends StatelessWidget {
  final IconData? icon;
  final String? title;
  final String? message;
  final Color? color;
  final bool? isExpanded;

  const OutlinedInfoCard({super.key, this.icon, this.title, this.message, this.color, this.isExpanded});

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
        color: color == null ? AppTheme.primaryColor.withAlpha(60) : color?.withAlpha(60),
      ),
      child: Row(
        children: [
          if (icon != null)...[
            Icon(icon, color: color ?? AppTheme.primaryColor),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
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
    return Container(
      width: isExpanded == true ? double.infinity : null,
      margin: const EdgeInsetsGeometry.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          side: const BorderSide(color: AppTheme.dangerColorActive),
          borderRadius: BorderRadius.circular(10),
        ),
        color: AppTheme.dangerColor.withAlpha(40)
      ),
      child: Row(
        children: [
          if (icon != null)...[
            Icon(icon, color: AppTheme.dangerColorActive),
            const SizedBox(width: 12),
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
                      color: AppTheme.dangerColorActive,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                if (message != null)...[
                  Text(
                    message!,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppTheme.dangerColorActive,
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
