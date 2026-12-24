import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/add_employee_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';

// The chrome the Add Employee and Edit Employee forms share: the strip of
// steps with how each stands, and the title of the step on show.

/// The steps as chips, each showing how it stands, with an optional progress bar
/// under them.
class EmployeeStepStrip extends StatelessWidget {
  final AddEmployeeStep selected;
  final AddEmployeeStepState Function(AddEmployeeStep step) stateOf;
  final ValueChanged<AddEmployeeStep> onSelect;
  final Map<AddEmployeeStep, GlobalKey> keys;

  /// 0..1; null for no bar.
  final double? progress;

  const EmployeeStepStrip({
    super.key,
    required this.selected,
    required this.stateOf,
    required this.onSelect,
    required this.keys,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: kToolbarHeight,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              spacing: 8,
              children: [
                for (final step in AddEmployeeStep.values)
                  EmployeeStepChip(
                    key: keys[step],
                    step: step,
                    index: AddEmployeeStep.values.indexOf(step),
                    state: stateOf(step),
                    selected: selected == step,
                    onTap: () => onSelect(step),
                  ),
              ],
            ),
          ),
        ),
        if (progress != null)
          LinearProgressIndicator(value: progress, minHeight: 4)
        else
          const SizedBox(height: 4),
      ],
    );
  }
}

class EmployeeStepChip extends StatelessWidget {
  final AddEmployeeStep step;
  final int index;
  final AddEmployeeStepState state;
  final bool selected;
  final VoidCallback onTap;

  const EmployeeStepChip({
    super.key,
    required this.step,
    required this.index,
    required this.state,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (IconData icon, Color color) = switch (state) {
      AddEmployeeStepState.complete => (
        Icons.check_circle_rounded,
        AppStatusColors.base(StatusTone.success),
      ),
      AddEmployeeStepState.incomplete => (
        step.isRequired
            ? Icons.radio_button_unchecked_rounded
            : Icons.error_outline_rounded,
        step.isRequired
            ? AppStatusColors.base(StatusTone.warning)
            : AppTheme.dangerColor,
      ),
      AddEmployeeStepState.empty => (
        Icons.remove_circle_outline_rounded,
        theme.hintColor,
      ),
      AddEmployeeStepState.modified => (
        Icons.edit_rounded,
        AppStatusColors.base(StatusTone.info),
      ),
    };
    final primary = theme.colorScheme.primary;
    return Tooltip(
      message: step.description,
      child: Material(
        color: selected ? primary.withAlpha(35) : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? primary : theme.dividerColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: context.statusColors.readableGraphic(color),
                ),
                Text(
                  '${index + 1}. ${step.label}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.bold : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The title of the step on show.
class EmployeeStepHeader extends StatelessWidget {
  final AddEmployeeStep step;
  final int index;

  const EmployeeStepHeader({
    super.key,
    required this.step,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: 12,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppTheme.primaryColor,
          child: Text(
            '${index + 1}',
            style: textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                step.label,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(step.description, style: textTheme.labelLarge),
            ],
          ),
        ),
        if (!step.isRequired)
          GenericChip(
            label: 'Optional',
            color: AppStatusColors.base(StatusTone.neutral),
            fontSize: textTheme.labelLarge?.fontSize,
          ),
      ],
    );
  }
}
