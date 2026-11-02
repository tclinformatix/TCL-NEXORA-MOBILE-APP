import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import 'company_group_utils.dart';

// The website, date and headquarters helpers are the company group's
// (`company_group_utils.dart`): `Company.website` is the same Django `URLField`,
// and `founded_date` / `created_at` read the same way.

/// A company's status colour: green while it trades, grey when it does not,
/// orange when suspended, red once dissolved.
Color companyStatusColor(String status) => switch (status.toUpperCase()) {
  'ACTIVE' => Colors.green,
  'INACTIVE' => Colors.grey,
  'SUSPENDED' => Colors.orange,
  'DISSOLVED' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The status as a small coloured chip; [label] is the server's display text.
class CompanyStatusChip extends StatelessWidget {
  final String status;
  final String label;

  const CompanyStatusChip({
    super.key,
    required this.status,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: label,
      color: companyStatusColor(status),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// A company's picture: the image at [url] in a rounded square, or a building
/// icon while there is none (or it cannot be loaded). The same tile as the
/// company group's.
class CompanyLogo extends StatelessWidget {
  final String? url;
  final double size;

  const CompanyLogo({super.key, required this.url, this.size = 48});

  @override
  Widget build(BuildContext context) => CompanyGroupLogo(url: url, size: size);
}

/// What a company is to its group: the parent, a sister concern, or neither.
enum CompanyGroupRole {
  parent('Parent / Holding Company', Colors.indigo),
  sister('Sister Concern', Colors.teal),
  independent('Independent Entity', Colors.blueGrey);

  final String label;
  final Color color;

  const CompanyGroupRole(this.label, this.color);

  static CompanyGroupRole of({
    required bool isParentCompany,
    required bool isSisterConcern,
  }) {
    if (isParentCompany) return CompanyGroupRole.parent;
    if (isSisterConcern) return CompanyGroupRole.sister;
    return CompanyGroupRole.independent;
  }
}
