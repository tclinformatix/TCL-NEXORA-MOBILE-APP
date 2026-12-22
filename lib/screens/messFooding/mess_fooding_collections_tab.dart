import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../providers/messFoodingProviders/mess_fooding_collection_provider.dart';
import '../../repositories/employeeRepositories/employee_bulk_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../employees/modals/employee_bulk_modals.dart';
import 'mess_fooding_entry_tab.dart';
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
          showAppSheet<Map<String, dynamic>>(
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
        if (!provider.hasBulkUploadPermission) return const [];
        return [
          MessFoodingTabAction(
            icon: Icons.layers_outlined,
            color: Colors.teal,
            tooltip: 'Bulk Operations',
            onPressed: () => _openBulkChooser(context, provider),
          ),
        ];
      },
      itemBuilder: (context, item, actions) =>
          MessFoodingCollectionCard(item: item, actions: actions),
    );
  }

  /// The tab has one floating entry for both bulk flows (upload, and the
  /// history of past uploads), which this chooser splits.
  Future<void> _openBulkChooser(
    BuildContext context,
    MessFoodingCollectionProvider provider,
  ) async {
    final choice = await showDialog<_BulkChoice>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Bulk Operations'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, _BulkChoice.upload),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.upload_file_rounded),
              title: Text('Bulk Upload'),
              subtitle: Text('Add or update records from a file'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, _BulkChoice.history),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.history_rounded),
              title: Text('Upload History'),
              subtitle: Text('Past uploads and their results'),
            ),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;

    final repository = context.read<MessFoodingCollectionBulkRepository>();
    // An import changes the list and the header's totals behind the sheet.
    Future<void> refresh() async {
      await provider.fetchItems();
      await onChanged();
    }

    switch (choice) {
      case _BulkChoice.upload:
        await showAppSheet<void>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          requestFocus: false,
          builder: (_) => EmployeeBulkUploadModal(
            companyId: companyId,
            companyName: header.title,
            repository: repository,
            formats: provider.bulkFormats,
            params: {'mess_fooding_header_id': '${header.id}'},
            title: 'Bulk Upload Collection Records',
            intro: 'Record meal collections for ',
            rowNoun: 'employee per date',
            onCompleted: (_) => refresh(),
          ),
        );
      case _BulkChoice.history:
        await showAppSheet<void>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          requestFocus: false,
          builder: (_) => EmployeeBulkHistoryModal(
            companyId: companyId,
            repository: repository,
            title: 'Collection Records Bulk Upload History',
            onCompleted: (_) => refresh(),
          ),
        );
    }
  }
}

enum _BulkChoice { upload, history }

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
