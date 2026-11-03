import 'package:material_ui/material_ui.dart';

import '../../../widgets/general/chips.dart';

// The "City, Country" line and the date helpers are the company group's
// (`company_group_utils.dart`): the location stores the same ISO country code
// and city text, and its dates read the same way.

/// Green while the location operates, grey when it does not.
Color companyLocationStatusColor(bool isActive) =>
    isActive ? Colors.green : Colors.grey;

/// Active / Inactive as a small coloured chip.
class CompanyLocationStatusChip extends StatelessWidget {
  final bool isActive;

  const CompanyLocationStatusChip({super.key, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: isActive ? 'Active' : 'Inactive',
      color: companyLocationStatusColor(isActive),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// The location code as a blue chip: the same on the list card and the details
/// page.
class CompanyLocationCodeChip extends StatelessWidget {
  final String code;

  const CompanyLocationCodeChip({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: code,
      color: Colors.blue,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
      // padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    );
  }
}

/// The location type as a blue-grey outlined chip: the same on the list card and
/// the details page.
class CompanyLocationTypeChip extends StatelessWidget {
  final String label;

  const CompanyLocationTypeChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return OutlinedChip(
      label: label,
      color: Colors.grey,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    );
  }
}

/// The phone as the API will accept it. `phone` is a `PhoneNumberField` and the
/// backend sets no default region, so a number needs its country code
/// (`+880 1700-000000`); anything else is refused with a 400. Empty is valid
/// (the field is optional).
bool isValidLocationPhone(String input) {
  final text = input.trim();
  if (text.isEmpty) return true;
  if (!text.startsWith('+')) return false;
  if (!RegExp(r'^\+[0-9\s\-().]+$').hasMatch(text)) return false;
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '').length;
  return digits >= 7 && digits <= 15;
}

/// The location ID prefix: a positive whole number (the API stores it as text
/// and uses it to build employee IDs).
bool isValidLocationIdPrefix(String input) {
  final text = input.trim();
  if (!RegExp(r'^[0-9]+$').hasMatch(text)) return false;
  return (int.tryParse(text) ?? 0) > 0;
}
