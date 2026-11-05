import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/company_relationship_models.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'company_group_utils.dart';

// The date helpers are the company group's (`company_group_utils.dart`): a
// relationship's dates read the same way.

// ── Relationship type ───────────────────────────────────────────────────────

/// How a relationship type looks: its colour and icon, matching the web's
/// variants (primary / info / success / warning / purple / danger / secondary).
class CompanyRelationshipTypeStyle {
  final Color color;
  final IconData icon;

  const CompanyRelationshipTypeStyle(this.color, this.icon);
}

/// The style of a stored type code; anything unknown looks like "Other".
CompanyRelationshipTypeStyle companyRelationshipTypeStyle(String type) {
  switch (type) {
    case 'SUBSIDIARY':
      return const CompanyRelationshipTypeStyle(
        Colors.blue,
        Icons.account_tree_outlined,
      );
    case 'SISTER':
      return const CompanyRelationshipTypeStyle(
        Colors.cyan,
        Icons.groups_outlined,
      );
    case 'PARTNER':
      return const CompanyRelationshipTypeStyle(
        Colors.green,
        Icons.handshake_outlined,
      );
    case 'VENDOR':
      return const CompanyRelationshipTypeStyle(
        Colors.orange,
        Icons.inventory_2_outlined,
      );
    case 'CLIENT':
      return const CompanyRelationshipTypeStyle(
        Colors.purple,
        Icons.how_to_reg_outlined,
      );
    case 'COMPETITOR':
      return const CompanyRelationshipTypeStyle(
        Colors.red,
        Icons.shield_outlined,
      );
    default:
      return const CompanyRelationshipTypeStyle(
        Colors.grey,
        Icons.link_rounded,
      );
  }
}

/// The relationship type as a coloured outlined chip: the same on the list
/// card, the details page and the form's preview.
class CompanyRelationshipTypeChip extends StatelessWidget {
  final String type;
  final String label;

  const CompanyRelationshipTypeChip({
    super.key,
    required this.type,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedChip(
      label: label,
      color: companyRelationshipTypeStyle(type).color,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    );
  }
}

// ── Validity ────────────────────────────────────────────────────────────────

/// Green while the relationship is in force, red once it has ended.
Color companyRelationshipStatusColor(bool isActive) =>
    isActive ? Colors.green : Colors.red;

/// Active / Expired as a small coloured chip.
class CompanyRelationshipStatusChip extends StatelessWidget {
  final bool isActive;

  const CompanyRelationshipStatusChip({super.key, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: isActive ? 'Active' : 'Expired',
      color: companyRelationshipStatusColor(isActive),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// One entry of the validity filter: [value] `true` = in force, `false` =
/// ended.
class CompanyRelationshipStatusChoice {
  final bool value;
  final String label;

  const CompanyRelationshipStatusChoice(this.value, this.label);
}

const List<CompanyRelationshipStatusChoice> companyRelationshipStatusChoices = [
  CompanyRelationshipStatusChoice(true, 'Active'),
  CompanyRelationshipStatusChoice(false, 'Expired'),
];

// ── Formatting ──────────────────────────────────────────────────────────────

/// "Jan 02, 2024 – Dec 31, 2026", "Jan 02, 2024 – Ongoing" or "Until Dec 31,
/// 2026"; `null` when the relationship has no dates at all.
String? formatRelationshipPeriod(DateTime? start, DateTime? end) {
  if (start == null && end == null) return null;
  if (start == null) return 'Until ${formatCompanyGroupDate(end)}';
  return '${formatCompanyGroupDate(start)} – '
      '${end == null ? 'Ongoing' : formatCompanyGroupDate(end)}';
}

// ── Form rules ──────────────────────────────────────────────────────────────

/// `ownership_percentage` is a `DecimalField(max_digits=5, decimal_places=2)`
/// refused outside 0–100: up to three digits and two decimals while typing.
final TextInputFormatter ownershipPercentageFormatter =
    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?$'));

/// The stake as the API will accept it: empty (it is optional) or a number from
/// 0 to 100.
bool isValidOwnershipPercentage(String input) {
  final text = input.trim();
  if (text.isEmpty) return true;
  final value = double.tryParse(text);
  return value != null && value >= 0 && value <= 100;
}

// ── Flow banner ─────────────────────────────────────────────────────────────

/// "From company → type → To company" as the details hero and the form's live
/// preview draw it: the two companies as boxes, the relationship between them
/// as a coloured chip with the stake beside it.
class CompanyRelationshipFlow extends StatelessWidget {
  final String fromName;
  final String toName;

  /// The text shown for a company that is not chosen yet.
  final String fromPlaceholder;
  final String toPlaceholder;
  final String fromShortName;
  final String toShortName;
  final String type;
  final String typeLabel;
  final double? ownershipPercentage;

  /// "Effective: Jan 02, 2024", under the type.
  final String? effective;

  /// Opens the company; absent when the user may not view companies.
  final VoidCallback? onFromTap;
  final VoidCallback? onToTap;

  const CompanyRelationshipFlow({
    super.key,
    required this.fromName,
    required this.toName,
    this.fromPlaceholder = 'Select source company',
    this.toPlaceholder = 'Select target company',
    this.fromShortName = '',
    this.toShortName = '',
    required this.type,
    required this.typeLabel,
    this.ownershipPercentage,
    this.effective,
    this.onFromTap,
    this.onToTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = companyRelationshipTypeStyle(type);
    final stake = ownershipPercentage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CompanyBox(
          key: const ValueKey('flow-from'),
          caption: 'Source company (from)',
          name: fromName,
          placeholder: fromPlaceholder,
          shortName: fromShortName,
          icon: Icons.domain_rounded,
          color: Colors.blue,
          onTap: onFromTap,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Icon(Icons.arrow_downward_rounded, size: 20, color: style.color),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  GenericChip(
                    label: typeLabel,
                    color: style.color,
                    fontSize: theme.textTheme.labelLarge?.fontSize,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                  ),
                  if (stake != null)
                    OutlinedChip(
                      label: '${formatOwnershipPercentage(stake)} stake',
                      color: Colors.blueGrey,
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                ],
              ),
              if (effective != null) ...[
                const SizedBox(height: 4),
                Text(effective!, style: theme.textTheme.labelLarge),
              ],
              const SizedBox(height: 4),
              Icon(Icons.arrow_downward_rounded, size: 20, color: style.color),
            ],
          ),
        ),
        _CompanyBox(
          key: const ValueKey('flow-to'),
          caption: 'Target company (to)',
          name: toName,
          placeholder: toPlaceholder,
          shortName: toShortName,
          icon: Icons.apartment_rounded,
          color: Colors.teal,
          onTap: onToTap,
        ),
      ],
    );
  }
}

class _CompanyBox extends StatelessWidget {
  final String caption;
  final String name;
  final String placeholder;
  final String shortName;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _CompanyBox({
    super.key,
    required this.caption,
    required this.name,
    required this.placeholder,
    required this.shortName,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = name.trim().isNotEmpty;

    return InkWell(
      onTap: onTap,
      customBorder: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          color: color.withAlpha(24),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: color.withAlpha(90)),
          ),
        ),
        child: Row(
          spacing: 12,
          children: [
            Icon(icon, color: color),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(caption, style: theme.textTheme.labelLarge),
                  if (chosen)
                    NameWithShortName(
                      name: name,
                      shortName: shortName,
                      nameStyle: theme.textTheme.bodySmall?.copyWith(
                        color: theme.textTheme.bodyMedium?.color,
                        fontWeight: FontWeight.bold,
                        decoration: onTap != null
                            ? TextDecoration.underline
                            : null,
                      ),
                    )
                  else
                    Text(
                      placeholder,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: color, size: 20),
          ],
        ),
      ),
    );
  }
}
