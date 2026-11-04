import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/employee_id_settings_models.dart';
import '../../../widgets/general/chips.dart';

// The date helpers are the company group's (`company_group_utils.dart`).

/// Green while the settings are in use, grey when they are not.
Color employeeIdSettingsStatusColor(bool isActive) =>
    isActive ? Colors.green : Colors.grey;

/// The two states the list's status filter offers.
const List<EmployeeIdChoice> employeeIdStatusChoices = [
  EmployeeIdChoice('true', 'Active'),
  EmployeeIdChoice('false', 'Inactive'),
];

/// Active / Inactive as a small coloured chip (the details page's; the list card
/// uses a [SolidColorChip]).
class EmployeeIdSettingsStatusChip extends StatelessWidget {
  final bool isActive;

  const EmployeeIdSettingsStatusChip({super.key, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: isActive ? 'Active' : 'Inactive',
      color: employeeIdSettingsStatusColor(isActive),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// The case style ("UPPERCASE") as a tinted chip: the same on the list card and
/// the details page.
class EmployeeIdCaseChip extends StatelessWidget {
  final String label;

  const EmployeeIdCaseChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: label,
      color: Colors.blue,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// The prefixes the ID carries, each its own outlined chip in a wrap ("Company",
/// "Location"); a single "None" chip for a number-only ID.
class EmployeePrefixChips extends StatelessWidget {
  final List<String> prefixes;
  final bool? isRightAlign;

  const EmployeePrefixChips({super.key, required this.prefixes, this.isRightAlign});

  @override
  Widget build(BuildContext context) {
    final fontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      alignment: isRightAlign == true ? WrapAlignment.end : WrapAlignment.start,
      children: [
        for (final prefix in prefixes.isEmpty ? const ['None'] : prefixes)
          OutlinedChip(
            label: prefix,
            color: Colors.teal,
            fontSize: fontSize,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          ),
      ],
    );
  }
}

/// Slightly denser outlined / elevated buttons for the details page and the
/// analysis sheet: less padding, a smaller label and icon, a lower minimum
/// height. Only what it names is overridden; the rest is the theme's.
ButtonStyle employeeIdDenseButtonStyle(BuildContext context) => ButtonStyle(
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  ),
  textStyle: WidgetStatePropertyAll(
    Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12),
  ),
  minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
  iconSize: const WidgetStatePropertyAll(16),
  visualDensity: VisualDensity.compact,
);

/// An ID, template or prefix in a monospace face, so its characters line up and
/// `0` and `O` differ.
TextStyle? employeeIdTextStyle(BuildContext context, {TextStyle? base}) =>
    (base ?? Theme.of(context).textTheme.bodySmall)?.copyWith(
      fontFamily: 'monospace',
      fontWeight: FontWeight.bold,
    );

// ── The ID a set of settings produces ────────────────────────────────────────

const String companyPrefixTag = '{company_prefix}';
const String locationPrefixTag = '{location_prefix}';
const String departmentPrefixTag = '{department_prefix}';
const String idNumberTag = '{id_number}';

/// The server's case rule for the prefixes (`_format_case`). "Title Case" is
/// Python's `str.title()`: a capital after every non-letter, the rest lower.
String applyEmployeeIdCase(String text, String caseFormat) {
  switch (caseFormat) {
    case 'lower':
      return text.toLowerCase();
    case 'title':
      final out = StringBuffer();
      var startOfWord = true;
      for (final rune in text.runes) {
        final char = String.fromCharCode(rune);
        final isLetter = char.toLowerCase() != char.toUpperCase();
        out.write(startOfWord ? char.toUpperCase() : char.toLowerCase());
        startOfWord = !isLetter;
      }
      return out.toString();
    case 'original':
      return text;
    default:
      return text.toUpperCase();
  }
}

/// A sample ID for settings that are not saved yet (the form's live preview),
/// worked out the way the server builds a generated one: the prefixes the
/// settings switch on, cased, the number padded to [idLength] or left bare, the
/// template filled in — and a [separator] the template does not already contain
/// joins the non-empty parts instead.
///
/// The prefixes are stand-ins ("LOC" for the location): the real ones depend on
/// the location and department the ID is generated for.
String simulateEmployeeId({
  required String idFormat,
  required bool useCompanyPrefix,
  required bool useLocationPrefix,
  required bool useDepartmentPrefix,
  required int idLength,
  required String paddingType,
  required int startingNumber,
  required String caseFormat,
  String separator = '',
  String companyPrefix = 'CMP',
  String locationPrefix = 'LOC',
  String departmentPrefix = 'DEP',
}) {
  final company = useCompanyPrefix
      ? applyEmployeeIdCase(companyPrefix, caseFormat)
      : '';
  final location = useLocationPrefix
      ? applyEmployeeIdCase(locationPrefix, caseFormat)
      : '';
  final department = useDepartmentPrefix
      ? applyEmployeeIdCase(departmentPrefix, caseFormat)
      : '';
  final start = startingNumber < 1 ? 1 : startingNumber;
  final number = paddingType == '0'
      ? start.toString().padLeft(idLength < 1 ? 1 : idLength, '0')
      : start.toString();

  if (separator.isNotEmpty && !idFormat.contains(separator)) {
    return [
      company,
      location,
      department,
      number,
    ].where((part) => part.isNotEmpty).join(separator);
  }
  return idFormat
      .replaceAll(companyPrefixTag, company)
      .replaceAll(locationPrefixTag, location)
      .replaceAll(departmentPrefixTag, department)
      .replaceAll(idNumberTag, number);
}

/// What the API would refuse about a format / prefix-switch combination, worded
/// for the form: the template must carry the number, and every prefix it names
/// must be switched on.
List<String> idFormatProblems({
  required String idFormat,
  required bool useCompanyPrefix,
  required bool useLocationPrefix,
  required bool useDepartmentPrefix,
}) {
  return [
    if (!idFormat.contains(idNumberTag))
      "The format template must contain '$idNumberTag'.",
    if (idFormat.contains(companyPrefixTag) && !useCompanyPrefix)
      "The format includes '$companyPrefixTag' but 'Use Company Prefix' is off.",
    if (idFormat.contains(locationPrefixTag) && !useLocationPrefix)
      "The format includes '$locationPrefixTag' but 'Use Location Prefix' is "
          'off.',
    if (idFormat.contains(departmentPrefixTag) && !useDepartmentPrefix)
      "The format includes '$departmentPrefixTag' but 'Use Department Prefix' "
          'is off.',
  ];
}
