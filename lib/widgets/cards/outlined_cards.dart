import 'package:material_ui/material_ui.dart';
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
          side: BorderSide(color: (color ?? AppTheme.primaryColor).withAlpha(160)),
          borderRadius: BorderRadius.circular(10),
        ),
        color: (color ?? AppTheme.primaryColor).withAlpha(20),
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
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
//
// class SectionCard extends StatelessWidget {
//   final String title;
//   final IconData icon;
//   final Widget child;
//   final double? minHeight;
//   final Color? backgroundColor;
//   final Color? titleColor;
//
//   const SectionCard({
//     super.key,
//     required this.title,
//     required this.icon,
//     required this.child,
//     this.minHeight,
//     this.backgroundColor,
//     this.titleColor,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     final accent = titleColor ?? AppTheme.primaryColor;
//     return Container(
//       constraints: BoxConstraints(minHeight: minHeight ?? 100),
//       padding: const EdgeInsets.all(16),
//       decoration: ShapeDecoration(
//         color: backgroundColor ?? Theme.of(context).cardTheme.color,
//         shape: RoundedSuperellipseBorder(
//           borderRadius: BorderRadius.circular(16),
//           side: BorderSide(color: Theme.of(context).dividerColor),
//         ),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Icon(icon, size: 19, color: accent),
//               const SizedBox(width: 8),
//               Expanded(
//                 child: Text(
//                   title,
//                   style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                     fontWeight: FontWeight.bold,
//                     color: titleColor,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//           child,
//         ],
//       ),
//     );
//   }
// }

