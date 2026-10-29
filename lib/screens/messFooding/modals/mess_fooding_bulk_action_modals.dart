import 'package:material_ui/material_ui.dart';

import '../../../models/messFooding/mess_fooding_header_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../utils/mess_fooding_utils.dart';
import '../utils/mess_fooding_widgets.dart';

Color _actionColor(MessFoodingBulkAction action) => switch (action) {
  MessFoodingBulkAction.submit => AppTheme.primaryColor,
  MessFoodingBulkAction.finalize => Colors.green.shade700,
};

IconData _actionIcon(MessFoodingBulkAction action) => switch (action) {
  MessFoodingBulkAction.submit => Icons.upload_rounded,
  MessFoodingBulkAction.finalize => Icons.verified_rounded,
};

/// Confirms a bulk submit or finalize: lists exactly the headers that will be
/// acted on - the selected rows the action applies to - so what the user agrees
/// to is what is sent. Pops `true` on confirm.
class MessFoodingBulkActionConfirmationModal extends StatelessWidget {
  final MessFoodingBulkAction action;
  final List<MessFoodingHeaderModel> headers;

  const MessFoodingBulkActionConfirmationModal({
    super.key,
    required this.action,
    required this.headers,
  });

  @override
  Widget build(BuildContext context) {
    final color = _actionColor(action);
    final theme = Theme.of(context);
    final count = headers.length;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(_actionIcon(action), color: color, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${action.title} Headers',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 2),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: ShapeDecoration(
                        color: color.withAlpha(24),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: color.withAlpha(70)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, color: color),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Are you sure you want to ${action.verb} '
                              '$count mess fooding '
                              'header${count == 1 ? '' : 's'}? ${action.note}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: color,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Selected Headers ($count)',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final header in headers) ...[
                      _SelectedHeaderCard(header: header),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 2),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: count == 0
                            ? null
                            : () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(_actionIcon(action)),
                        label: Text(
                          '${action.verb[0].toUpperCase()}'
                          '${action.verb.substring(1)} $count '
                          'Header${count == 1 ? '' : 's'}',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedHeaderCard extends StatelessWidget {
  final MessFoodingHeaderModel header;

  const _SelectedHeaderCard({required this.header});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  header.locationName.isEmpty ? '-' : header.locationName,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              MessFoodingStatusChip(
                status: header.status,
                fontSize: theme.textTheme.labelMedium?.fontSize,
              ),
            ],
          ),
          Text(header.payPeriodName, style: theme.textTheme.labelMedium),
          Wrap(
            spacing: 24,
            runSpacing: 2,
            children: [
              TitleValueText(
                title: 'Disbursed:',
                value: formatMessFoodingAmount(header.totalDisbursed),
                style: theme.textTheme.labelLarge,
              ),
              TitleValueText(
                title: 'Payroll Due:',
                value: formatMessFoodingAmount(header.totalCollectable),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What a bulk submit / finalize did to each header. A request that reached the
/// server always gets one: the backend reports per header, so a "successful"
/// call can still list failures.
class MessFoodingBulkActionResultsDialog extends StatelessWidget {
  final MessFoodingBulkAction action;
  final MessFoodingBulkActionResult result;

  const MessFoodingBulkActionResultsDialog({
    super.key,
    required this.action,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 8, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.all(16),
      title: Row(
        children: [
          Expanded(child: Text('${action.title} Results')),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 620,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _ResultMetric(
                        label: 'Successful',
                        value: result.successCount,
                        color: Colors.green.shade700,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ResultMetric(
                        label: 'Failed',
                        value: result.failedCount,
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (result.results.isEmpty)
                  const Center(child: Text('No header-level results returned.'))
                else
                  for (final item in result.results) ...[
                    _ResultRow(item: item),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _ResultMetric extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _ResultMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: color.withAlpha(24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withAlpha(90)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            '$value',
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final MessFoodingBulkActionItem item;

  const _ResultRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = item.success ? Colors.green.shade700 : AppTheme.dangerColor;
    final title = [
      if (item.location.isNotEmpty) item.location,
      if (item.payPeriod.isNotEmpty) item.payPeriod,
    ].join(' - ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.isEmpty ? 'Header #${item.id}' : title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedChip(
                label: item.success
                    ? (item.status.isEmpty ? 'Successful' : item.status)
                    : 'Failed',
                color: color,
              ),
            ],
          ),
          Text(item.message, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}
