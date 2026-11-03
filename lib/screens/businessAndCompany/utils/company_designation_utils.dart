import 'package:material_ui/material_ui.dart';

import '../../../widgets/general/chips.dart';

/// The designation code as a blue chip: the same on the list card and the
/// details page.
class DesignationCodeChip extends StatelessWidget {
  final String code;

  const DesignationCodeChip({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: code,
      color: Colors.blue,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// Whether a designation is a management and / or an executive one, as solid
/// chips like a status chip, right-aligned and wrapping; nothing when it is
/// neither.
class DesignationRoleChips extends StatelessWidget {
  final bool isManagement;
  final bool isExecutive;

  const DesignationRoleChips({
    super.key,
    required this.isManagement,
    required this.isExecutive,
  });

  @override
  Widget build(BuildContext context) {
    if (!isManagement && !isExecutive) return const SizedBox.shrink();
    final fontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 6,
      runSpacing: 4,
      children: [
        if (isManagement)
          SolidColorChip(
            label: 'Management',
            color: Colors.indigo,
            fontSize: fontSize,
          ),
        if (isExecutive)
          SolidColorChip(
            label: 'Executive',
            color: Colors.orange,
            fontSize: fontSize,
          ),
      ],
    );
  }
}

/// "1 employee" / "3 employees".
String designationEmployeeCountLabel(int count) =>
    '$count ${count == 1 ? 'employee' : 'employees'}';

/// The hierarchy weight: a whole number, `0` included (the model's default).
/// Higher is more senior.
bool isValidDesignationWeight(String input) =>
    RegExp(r'^[0-9]+$').hasMatch(input.trim());
