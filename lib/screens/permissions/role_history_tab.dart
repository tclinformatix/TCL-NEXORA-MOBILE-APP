import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/role_details_provider.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/audit_history_timeline_list.dart';
import 'utils/role_utils.dart';

/// The role's change trail. Read when first shown, and again after a change.
class RoleHistoryTab extends StatelessWidget {
  const RoleHistoryTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoleDetailsProvider>();
    if (provider.historyStatus == DataUiStatus.initial) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && provider.historyStatus == DataUiStatus.initial) {
          provider.fetchHistory();
        }
      });
    }

    return switch (provider.historyStatus) {
      DataUiStatus.initial ||
      DataUiStatus.loading => const Center(child: CircularProgressIndicator()),
      DataUiStatus.error => RoleMessageView(
        message: provider.historyError ?? 'Failed to load history',
        onAction: provider.fetchHistory,
      ),
      DataUiStatus.empty => const RoleMessageView(
        icon: Icons.history_rounded,
        message: 'No changes recorded for this role yet.',
      ),
      DataUiStatus.loaded => RefreshIndicator(
        onRefresh: provider.fetchHistory,
        child: AuditHistoryTimelineList(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          items: [
            for (final entry in provider.history!.history)
              AuditHistoryTimelineItem.fromByIdEntry(entry),
          ],
        ),
      ),
    };
  }
}
