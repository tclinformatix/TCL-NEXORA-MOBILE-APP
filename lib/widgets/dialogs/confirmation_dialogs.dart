import 'package:material_ui/material_ui.dart';

import '../../theme/app_status_colors.dart';
import '../../theme/breakpoints.dart';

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
      constraints: dialogConstraints(
        MediaQuery.sizeOf(context).width,
        fill: content != null,
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.warning_amber_rounded, size: 48),
      iconColor: context.statusColors.text(StatusTone.danger),
      titlePadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.all(16),
      actionsPadding: const EdgeInsets.all(16),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: context.statusColors.text(StatusTone.danger),
        ),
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
          style: ElevatedButton.styleFrom(
            backgroundColor: context.statusColors.solid(StatusTone.danger),
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.delete_rounded),
          label: const Text('Delete'),
        ),
      ],
    );
  }
}

class ActionConfirmationDialog extends StatelessWidget {
  final IconData? icon;
  /// The dialog's accent: made readable for the icon and title, and darkened
  /// for the confirm button's white text. Defaults to neutral.
  final Color? primaryColor;
  final String title;
  final String? subtitle;
  final Widget? content;
  final bool isContentBoxed;
  final bool isIrreversible;
  final GlobalKey<FormState>? formKey;
  final Function()? onConfirm;
  final Function()? onCancel;
  final String confirmLabel;
  final IconData confirmIcon;

  const ActionConfirmationDialog({
    super.key,
    this.icon,
    this.primaryColor,
    required this.title,
    this.subtitle,
    this.content,
    this.isContentBoxed = false,
    required this.isIrreversible,
    this.onConfirm,
    this.onCancel,
    this.formKey,
    this.confirmLabel = 'Submit',
    this.confirmIcon = Icons.delete_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final accent = primaryColor ?? AppStatusColors.base(StatusTone.neutral);
    final ink = palette.readable(accent);
    return AlertDialog(
      constraints: dialogConstraints(
        MediaQuery.sizeOf(context).width,
        fill: content != null || formKey != null,
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      // icon: const Icon(Icons.check_circle_outline_rounded, size: 48),
      icon: icon != null ? Icon(icon, size: 48) : null,
      iconColor: ink,
      titlePadding: const EdgeInsets.symmetric(horizontal: 16),
      contentPadding: const EdgeInsets.all(16),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: ink),
      ),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (subtitle != null) ...[
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],

            if (content != null) ...[
              const SizedBox(height: 16),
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
      ),
      actions: [
        OutlinedButton(
          onPressed: () {
            if (onCancel != null) onCancel!();
            Navigator.pop(context);
          },
          style: OutlinedButton.styleFrom(shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12))),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            if (formKey != null && !formKey!.currentState!.validate()) return;
            onConfirm?.call();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: palette.solidBackground(accent),
            foregroundColor: Colors.white,
          ),
          icon: Icon(confirmIcon),
          label: Text(confirmLabel),
        ),
      ],
    );
  }
}

