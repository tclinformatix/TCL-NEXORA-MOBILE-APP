import 'package:material_ui/material_ui.dart';

import '../../../widgets/general/chips.dart';

/// The department ID prefix: a whole number, `0` included (the model's
/// default). The API stores it as text, accepts digits only, and uses it to
/// build employee IDs.
bool isValidDepartmentIdPrefix(String input) =>
    RegExp(r'^[0-9]+$').hasMatch(input.trim());

/// The department code as a blue chip: the same on the list card and the
/// details page.
class DepartmentCodeChip extends StatelessWidget {
  final String code;

  const DepartmentCodeChip({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: code,
      color: Colors.blue,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// A department's types as blue-grey outlined chips that wrap; nothing when
/// there are none.
class DepartmentTypeChips extends StatelessWidget {
  final List<String> names;
  final bool? isRightAlign;

  const DepartmentTypeChips({super.key, required this.names, this.isRightAlign});

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox.shrink();
    final fontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      alignment: isRightAlign == true ? WrapAlignment.end : WrapAlignment.start,
      children: [
        for (final name in names)
          OutlinedChip(
            label: name,
            color: Colors.grey,
            fontSize: fontSize,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          ),
      ],
    );
  }
}

/// "1 employee" / "3 employees".
String departmentEmployeeCountLabel(int count) =>
    '$count ${count == 1 ? 'employee' : 'employees'}';
