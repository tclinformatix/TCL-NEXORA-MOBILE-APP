import 'package:material_ui/material_ui.dart';

import '../../../widgets/erp/erp_widgets.dart';

/// What a log adds up to, above its list: for the whole company and, once
/// filters are set, for what they keep.
class AssetLogTotals extends StatelessWidget {
  final String label;
  final IconData icon;
  final double? all;
  final double? filtered;

  /// Whether filters or a search narrow the list.
  final bool isFiltered;

  const AssetLogTotals({
    super.key,
    required this.label,
    required this.icon,
    required this.all,
    required this.filtered,
    required this.isFiltered,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget value(String title, double? amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelMedium),
          const SizedBox(height: 2),
          Text(
            erpQuantity(amount),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            value('Total $label', all),
            if (isFiltered) value('Filtered $label', filtered),
          ],
        ),
      ),
    );
  }
}
