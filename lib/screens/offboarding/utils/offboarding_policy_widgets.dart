import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/offboarding_policy_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';

/// "3 Resignations" / "1 Termination" — how many records a policy is used by.
String offboardingPolicyUsage(int count, String recordName) =>
    '$count $recordName${count == 1 ? '' : 's'}';

/// List card for one notice-period policy: its name, its days, how many
/// resignations / terminations use it, and the start of its description. The menu
/// (Edit, Delete, View History) shows only the entries the user may use; with none
/// it is absent.
class OffboardingPolicyCard extends StatelessWidget {
  final OffboardingPolicyModel policy;

  /// "Resignation" / "Termination", for the usage chip.
  final String recordName;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const OffboardingPolicyCard({
    super.key,
    required this.policy,
    required this.recordName,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasMenu = onEdit != null || onDelete != null || onViewHistory != null;
    final description = policy.description;
    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            10,
            hasMenu ? 0 : 10,
            hasMenu ? 0 : 10,
            10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: hasMenu ? 10 : 0,
                        right: hasMenu ? 10 : 0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            policy.name.isEmpty
                                ? 'Policy #${policy.id}'
                                : policy.name,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              GenericChip(
                                label: policy.daysLabel,
                                color: AppTheme.primaryColor,
                              ),
                              GenericChip(
                                label: offboardingPolicyUsage(
                                  policy.linkedCount,
                                  recordName,
                                ),
                                color: policy.linkedCount > 0
                                    ? AppStatusColors.hue(AccentHue.teal)
                                    : AppStatusColors.base(StatusTone.neutral),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu) ...[
                    PopupMenuButton<void>(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        if (onEdit != null)
                          PopupMenuItem(
                            onTap: onEdit,
                            child: const Text('Edit'),
                          ),
                        if (onDelete != null)
                          PopupMenuItem(
                            onTap: onDelete,
                            child: const Text('Delete'),
                          ),
                        if (onViewHistory != null)
                          PopupMenuItem(
                            onTap: onViewHistory,
                            child: const Text('View History'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),

              if (description != null) ...[
                Padding(
                  padding: EdgeInsets.only(right: hasMenu ? 10 : 0),
                  child: TitleValueText(
                    title: 'Description:',
                    value: description,
                    style: textTheme.labelLarge,
                    maxLines: 3,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
