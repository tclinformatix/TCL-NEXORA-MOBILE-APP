import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_status_colors.dart';
import 'package:nexora/utils/string_transformations.dart';

enum ActionType {
  create,
  read,
  update,
  delete,
  action
}

enum CountType {
  record,
  field
}

ActionType resolveActionType(String action) {
  return switch (action.toUpperCase()) {
    "CREATE" => ActionType.create,
    "READ" => ActionType.read,
    "UPDATE" => ActionType.update,
    "DELETE" => ActionType.delete,
    _ => ActionType.action,
  };
}

StatusTone resolveActionTone(ActionType type) {
  return switch (type) {
    ActionType.create => StatusTone.success,
    ActionType.update => StatusTone.warning,
    ActionType.delete => StatusTone.danger,
    ActionType.read || ActionType.action => StatusTone.info,
  };
}

class ActionBadge extends StatelessWidget {
  final ActionType type;

  const ActionBadge({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final iconData = switch (type) {
      ActionType.create => Icons.add_rounded,
      ActionType.read => Icons.info_outline_rounded,
      ActionType.update => Icons.edit_rounded,
      ActionType.delete => Icons.delete_rounded,
      _ => Icons.info_outline_rounded,
    };
    final palette = context.statusColors;
    final tone = resolveActionTone(type);
    final backgroundColor = palette.fill(tone);
    final foregroundColor = palette.text(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconData, size: 14, color: foregroundColor),

          const SizedBox(width: 4),

          Text(
            type.name.capitalize(),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: foregroundColor
            )
          ),
        ],
      )
    );
  }
}

class CountBadge extends StatelessWidget {
  final CountType type;
  final int count;
  const CountBadge({super.key, required this.type, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: ShapeDecoration(
        color: Colors.black54,
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(
        type == CountType.record ? '$count records' : '$count fields',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white
        ),
      ),
    );
  }
}


