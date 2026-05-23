
import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:toastification/toastification.dart';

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

Color resolveActionColor(ActionType type) {
  return switch (type) {
    ActionType.create => Colors.green,
    ActionType.read => Colors.blue,
    ActionType.update => Colors.orange,
    ActionType.delete => AppTheme.dangerColor,
    _ => Colors.blue,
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
    final color = resolveActionColor(type).toMaterialColor;
    final backgroundColor = color.withAlpha(40);
    final foregroundColor = Theme.of(context).brightness == Brightness.dark ? color.shade400 : color.shade800;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconData, size: 16, color: foregroundColor),

          const SizedBox(width: 4),

          Text(
            type.name.capitalize(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Colors.white
        ),
      ),
    );
  }
}


