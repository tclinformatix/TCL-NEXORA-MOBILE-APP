import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../providers/messFoodingProviders/mess_fooding_disbursement_provider.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../theme/app_theme.dart';
import 'mess_fooding_entry_tab.dart';
import 'modals/mess_fooding_entry_modals.dart';
import 'utils/mess_fooding_utils.dart';

/// The "Disbursements" tab of a header: the money advanced to the mess, by date.
class MessFoodingDisbursementsTab extends StatelessWidget {
  final MessFoodingHeaderDetailModel header;
  final int companyId;
  final Future<void> Function() onChanged;

  const MessFoodingDisbursementsTab({
    super.key,
    required this.header,
    required this.companyId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MessFoodingEntryTab<
      MessFoodingDisbursementModel,
      MessFoodingDisbursementProvider
    >(
      headerId: header.id,
      companyId: companyId,
      canEditHeader: header.canEdit,
      title: 'Disbursements',
      entryName: 'disbursement',
      entryTitle: 'Disbursement',
      searchHint: 'Search disbursements...',
      emptyIcon: Icons.wallet_outlined,
      permissionFeature: PermissionFeature.messFoodingDisbursement,
      modelHistoryEndpoint: ApiEndpoints.messFoodingDisbursementModelHistory,
      modelHistoryName: 'Mess Fooding Disbursement',
      describe: (item) =>
          '${formatMessFoodingDate(item.date)} — '
          '${formatMessFoodingAmount(item.amount)}',
      idOf: (item) => item.id,
      onChanged: onChanged,
      openForm: (context, initial) =>
          showAppSheet<Map<String, dynamic>>(
            context: context,
            useSafeArea: true,
            isScrollControlled: true,
            requestFocus: false,
            builder: (_) => MessFoodingDisbursementFormModal(
              entryContext: MessFoodingEntryContext.of(header),
              initial: initial,
            ),
          ),
      summaryBuilder: (context, provider) => InfoCardDetailed(
        icon: Icons.wallet_outlined,
        color: AppTheme.primaryColor,
        title: 'Disbursement Summary',
        rows: [
          InfoRow(
            icon: Icons.payments_outlined,
            label: 'Total Disbursed',
            value: formatMessFoodingAmount(provider.grandTotal),
          ),
        ],
      ),
      itemBuilder: (context, item, actions) =>
          MessFoodingDisbursementCard(item: item, actions: actions),
    );
  }
}

/// One disbursement: its date and amount, with the row's menu.
class MessFoodingDisbursementCard extends StatelessWidget {
  final MessFoodingDisbursementModel item;
  final MessFoodingEntryCardActions actions;

  const MessFoodingDisbursementCard({
    super.key,
    required this.item,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = actions.hasAny;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          hasMenu ? 0 : 12,
          hasMenu ? 0 : 12,
          hasMenu ? 0 : 12,
        ),
        child: Row(
          children: [
            const Icon(Icons.wallet_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: hasMenu ? 12 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Text(
                      formatMessFoodingDate(item.date),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      formatMessFoodingAmount(item.amount),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (hasMenu)
              PopupMenuButton(
                itemBuilder: (context) => [
                  if (actions.onEdit != null)
                    PopupMenuItem(
                      onTap: actions.onEdit,
                      child: const Text('Edit'),
                    ),
                  if (actions.onDelete != null)
                    PopupMenuItem(
                      onTap: actions.onDelete,
                      child: const Text('Delete'),
                    ),
                  if (actions.onViewHistory != null)
                    PopupMenuItem(
                      onTap: actions.onViewHistory,
                      child: const Text('View History'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
