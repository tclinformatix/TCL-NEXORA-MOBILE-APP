import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';

class OutlinedErrorCard extends StatelessWidget {
  final String? title;
  final String? message;
  final bool? isExpanded;

  const OutlinedErrorCard({super.key, this.title, this.message, this.isExpanded});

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
        color: AppTheme.dangerColor.withAlpha(60)
      ),
      child: Column(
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
    );
  }
}
