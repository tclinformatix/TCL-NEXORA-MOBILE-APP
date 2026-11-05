import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/company_relationship_models.dart';
import '../../../widgets/general/chips.dart';

// ── Network (details page) ──────────────────────────────────────────────────

/// One company's neighbourhood as the details page lists it: the holdings that
/// hold it, the subsidiaries it holds and its sister concerns, each as a wrap of
/// chips ("Apex Textiles (51%)"), or "None". [hierarchy] is `null` when it could
/// not be loaded.
class CompanyNetworkPanel extends StatelessWidget {
  final String companyName;
  final CompanyHierarchy? hierarchy;
  final bool loading;

  const CompanyNetworkPanel({
    super.key,
    required this.companyName,
    required this.hierarchy,
    this.loading = false,
  });

  static String _chipLabel(CompanyHierarchyLink link) {
    final stake = link.ownershipPercentage;
    return stake == null || stake == 0
        ? link.name
        : '${link.name} (${formatOwnershipPercentage(stake)})';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = hierarchy;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            spacing: 6,
            children: [
              const Icon(Icons.business_rounded, size: 16),
              Expanded(
                child: Text(
                  '$companyName Network',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.textTheme.bodyMedium?.color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (h == null)
            Text(
              loading ? 'Loading…' : 'Hierarchy data unavailable',
              style: theme.textTheme.labelLarge,
            )
          else ...[
            _group(
              context,
              'Parent holdings',
              h.parents,
              'None (top-level entity)',
              Colors.blueGrey,
            ),
            _group(
              context,
              'Subsidiaries',
              h.subsidiaries,
              'None',
              Colors.blue,
            ),
            _group(context, 'Sister concerns', h.sisters, 'None', Colors.cyan),
          ],
        ],
      ),
    );
  }

  Widget _group(
    BuildContext context,
    String title,
    List<CompanyHierarchyLink> links,
    String none,
    Color color,
  ) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text('$title:', style: labelStyle),
        if (links.isEmpty)
          Text(none, style: labelStyle?.copyWith(fontStyle: FontStyle.italic))
        else
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final link in links)
                OutlinedChip(
                  label: _chipLabel(link),
                  color: color,
                  fontSize: labelStyle?.fontSize,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
