import 'package:material_ui/material_ui.dart';

import '../../../models/permissions/role_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../utils/date_formats.dart';

const Color roleSuccessColor = Colors.green;
const Color roleWarningColor = Colors.orange;

String roleDate(DateTime? value) =>
    value == null ? '—' : dateFormat('dd MMM yyyy').format(value.toLocal());

String roleDateTime(DateTime? value) => value == null
    ? '—'
    : dateFormat('dd MMM yyyy, h:mm a').format(value.toLocal());

/// "1 member", "3 members".
String counted(int count, String singular, [String? plural]) =>
    '$count ${count == 1 ? singular : plural ?? '${singular}s'}';

/// The colour a role is drawn in: inactive grey, system amber, else primary.
Color roleColor(RoleModel role) => !role.isActive
    ? Colors.grey
    : role.isSystemRole
    ? roleWarningColor
    : AppTheme.primaryColor;

IconData roleIcon(RoleModel role) => role.isSystemRole
    ? Icons.lock_outline_rounded
    : Icons.admin_panel_settings_outlined;

class RoleStatusChip extends StatelessWidget {
  final bool isActive;

  const RoleStatusChip({super.key, required this.isActive});

  @override
  Widget build(BuildContext context) => SolidColorChip(
    label: isActive ? 'Active' : 'Inactive',
    color: isActive ? roleSuccessColor : Colors.grey,
    fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
  );
}

class RoleTypeChip extends StatelessWidget {
  final bool isSystem;

  const RoleTypeChip({super.key, required this.isSystem});

  @override
  Widget build(BuildContext context) => GenericChip(
    label: isSystem ? 'System' : 'Custom',
    color: isSystem ? roleWarningColor : Colors.blueGrey,
  );
}

/// A tinted box for a warning, an impact or a note.
class RoleNotice extends StatelessWidget {
  final Color color;
  final IconData icon;
  final Widget child;

  const RoleNotice({
    super.key,
    required this.color,
    required this.icon,
    required this.child,
  });

  RoleNotice.text({
    super.key,
    required this.color,
    required this.icon,
    required String message,
  }) : child = Text(message);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withAlpha(80)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(icon, size: 20, color: color),
          Expanded(
            child: DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.bodySmall,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// A loading / empty / failed state, with an optional retry.
class RoleMessageView extends StatelessWidget {
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const RoleMessageView({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(
              icon,
              size: 40,
              color: Theme.of(context).textTheme.labelLarge?.color,
            ),
            Text(message, textAlign: TextAlign.center),
            if (onAction != null)
              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel ?? 'Try again'),
              ),
          ],
        ),
      ),
    );
  }
}

/// The bar pinned under a tab that has staged changes.
class RoleStagedChangesBar extends StatelessWidget {
  final String summary;
  final bool busy;
  final VoidCallback onDiscard;
  final VoidCallback onApply;

  const RoleStagedChangesBar({
    super.key,
    required this.summary,
    required this.busy,
    required this.onDiscard,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  summary,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                onPressed: busy ? null : onDiscard,
                child: const Text('Discard'),
              ),
              ElevatedButton.icon(
                onPressed: busy ? null : onApply,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: const Text('Apply'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
