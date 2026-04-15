import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class DeleteDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? content;
  final bool isIrreversible;
  final Function()? onDelete;

  const DeleteDialog({
    super.key,
    required this.title,
    this.subtitle,
    this.content,
    required this.isIrreversible,
    this.onDelete
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.warning_amber_rounded, size: 48),
      iconColor: AppTheme.dangerColor,
      titlePadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.all(16),
      actionsPadding: const EdgeInsets.all(16),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.dangerColor),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (subtitle != null) ...[
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
          ],

          if (content != null) ...[
            Container(
              width: double.infinity,
              decoration: ShapeDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
              ),
              padding: const EdgeInsets.all(16),
              child: content!
            ),
          ],
          if (isIrreversible)...[
            const SizedBox(height: 16),
            Text(
              'This action can not be undone.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: onDelete,
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.dangerColor, foregroundColor: Colors.white),
          icon: const Icon(Icons.delete_rounded),
          label: const Text('Delete'),
        ),
      ],
    );
  }
}

class ActionConfirmationDialog extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? content;
  final bool isContentBoxed;
  final bool isIrreversible;
  final Function()? onConfirm;
  final Function()? onCancel;

  const ActionConfirmationDialog({super.key, required this.icon, this.iconColor = Colors.grey, required this.title, this.subtitle, this.content, this.isContentBoxed = false, required this.isIrreversible, this.onConfirm, this.onCancel});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      // icon: const Icon(Icons.check_circle_outline_rounded, size: 48),
      icon: Icon(icon, size: 48),
      iconColor: iconColor,
      titlePadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.all(16),
      actionsPadding: const EdgeInsets.all(16),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.green),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (subtitle != null) ...[
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
          ],

          if (content != null) ...[
            isContentBoxed ? Container(
              width: double.infinity,
              decoration: ShapeDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
              ),
              padding: const EdgeInsets.all(16),
              child: content!
            ) : content!,
          ],
          if (isIrreversible)...[
            const SizedBox(height: 20),
            Text(
              'This action can not be undone.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () {
            if (onCancel != null) onCancel!();
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: onConfirm,
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
          icon: const Icon(Icons.delete_rounded),
          label: const Text('Submit'),
        ),
      ],
    );
  }
}

