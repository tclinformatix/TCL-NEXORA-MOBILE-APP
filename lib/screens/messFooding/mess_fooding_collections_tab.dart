import 'package:material_ui/material_ui.dart';

import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../providers/messFoodingProviders/mess_fooding_collection_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import 'mess_fooding_entry_tab.dart';
import 'modals/mess_fooding_bulk_upload_modal.dart';
import 'modals/mess_fooding_entry_modals.dart';
import 'utils/mess_fooding_utils.dart';

/// The "Collection Records" tab of a header: what each employee owes the mess
/// for a day, to be withheld from their salary.
class MessFoodingCollectionsTab extends StatelessWidget {
  final MessFoodingHeaderDetailModel header;
  final int companyId;

  /// What is left of the header's disbursements (shown in the form, since the
  /// backend refuses a collection that would exceed them). Null while unknown.
  final double? remainingBudget;
  final Future<void> Function() onChanged;

  const MessFoodingCollectionsTab({
    super.key,
    required this.header,
    required this.companyId,
    required this.remainingBudget,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MessFoodingEntryTab<
      MessFoodingCollectionModel,
      MessFoodingCollectionProvider
    >(
      headerId: header.id,
      companyId: companyId,
      canEditHeader: header.canEdit,
      title: 'Collection Records',
      entryName: 'collection record',
      entryTitle: 'Collection Record',
      searchHint: 'Search by employee name or ID...',
      emptyIcon: Icons.groups_2_outlined,
      permissionFeature: PermissionFeature.messFoodingCollection,
      modelHistoryEndpoint: ApiEndpoints.messFoodingCollectionModelHistory,
      modelHistoryName: 'Mess Fooding Collection',
      describe: (item) =>
          '${item.employeeName} (${item.employeeId}) — '
          '${formatMessFoodingDate(item.date)}',
      idOf: (item) => item.id,
      onChanged: onChanged,
      openForm: (context, initial) =>
          showModalBottomSheet<Map<String, dynamic>>(
            context: context,
            useSafeArea: true,
            isScrollControlled: true,
            requestFocus: false,
            builder: (_) => MessFoodingCollectionFormModal(
              companyId: companyId,
              entryContext: MessFoodingEntryContext.of(header),
              initial: initial,
              // Editing frees the record's own amount.
              remainingBudget: remainingBudget == null
                  ? null
                  : remainingBudget! + (initial?.amount ?? 0),
            ),
          ),
      extraActionsBuilder: (context, provider) {
        final payPeriodId = header.payPeriod?.id;
        if (!provider.hasBulkUploadPermission || payPeriodId == null) {
          return const [];
        }
        return [
          MessFoodingTabAction(
            icon: Icons.upload_file_rounded,
            color: Colors.teal,
            tooltip: 'Bulk Upload',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (_) => MessFoodingBulkUploadModal(
                payPeriodId: payPeriodId,
                headerTitle: header.title,
                onUploaded: onChanged,
              ),
            ),
          ),
        ];
      },
      itemBuilder: (context, item, actions) =>
          MessFoodingCollectionCard(item: item, actions: actions),
    );
  }
}

/// One collection record: the employee, the date and the amount, with the
/// row's menu.
class MessFoodingCollectionCard extends StatelessWidget {
  final MessFoodingCollectionModel item;
  final MessFoodingEntryCardActions actions;

  const MessFoodingCollectionCard({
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
            const Icon(Icons.person_outline_rounded),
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
                      item.employeeName.isEmpty
                          ? item.employeeId
                          : item.employeeName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.employeeName.isNotEmpty)
                      Text(item.employeeId, style: theme.textTheme.labelLarge),
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Date:',
                          value: formatMessFoodingDate(item.date),
                          style: theme.textTheme.labelLarge,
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
