import 'package:flutter/material.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../theme/app_theme.dart';

// class NoPermission extends StatelessWidget {
//   const NoPermission({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 16),
//       child: Column(
//         mainAxisSize: MainAxisSize.min,
//         mainAxisAlignment: MainAxisAlignment.center,
//         crossAxisAlignment: CrossAxisAlignment.center,
//         children: [
//           Icon(
//             Icons.lock_outline_rounded,
//             size: 100,
//             color: Colors.grey.withAlpha(120),
//           ),
//           const SizedBox(height: 12),
//
//           const Text(
//             'You do not have permission to view this page',
//           ),
//         ],
//       ),
//     );
//   }
// }

class NoPermissionDialog extends StatelessWidget {
  final PermissionCheckRequest requiredPermission;
  const NoPermissionDialog({super.key, required this.requiredPermission});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.lock_outline_rounded, size: 48),
      iconColor: AppTheme.dangerColor,
      titlePadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.all(16),
      actionsPadding: const EdgeInsets.all(16),
      title: Text(
        'Access Denied',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.dangerColor),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              text: "You don't have permission to view ",
              style: Theme.of(context).textTheme.bodyMedium,
              children: [
                TextSpan(
                  text: requiredPermission.feature.split('-').map((e) => e.capitalize()).toList(growable: false).join(' '),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  )
                ),
              ]
            ),
          ),

          const SizedBox(height: 8),

          Container(
            width: double.infinity,
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TitleValueText(
                  title: 'Feature: ',
                  value: requiredPermission.feature,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  valueStyle: Theme.of(context).textTheme.bodySmall,
                ),
                TitleValueText(
                  title: 'Required Action: ',
                  value: requiredPermission.action,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  valueStyle: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          Text(
            "Contact your administrator to request access to this feature.",
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: () {

            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh Permissions'),
          ),
        ],
      ),
    );
  }
}
