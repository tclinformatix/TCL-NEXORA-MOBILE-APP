import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/permissions/role_access_models.dart';
import '../../../providers/permissionProviders/bulk_operations_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/general/pagination_navigation_widget.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../app_shell.dart';
import '../utils/role_utils.dart';

/// The restore points left by bulk changes, each undoable.
class BulkOperationsView<P extends BulkOperationsProvider>
    extends StatefulWidget {
  /// The list screen this one was opened from.
  final String currentRoute;
  final String backTooltip;

  /// "role", "employee": what an operation changed. One that targets roles says
  /// "role" whatever this is.
  final String noun;
  final String title;

  /// Defaults to the grant / revoke wording.
  final String? subtitle;

  const BulkOperationsView({
    super.key,
    required this.currentRoute,
    required this.backTooltip,
    required this.noun,
    this.title = 'Bulk Operations',
    this.subtitle,
  });

  @override
  State<BulkOperationsView<P>> createState() => _BulkOperationsViewState<P>();
}

class _BulkOperationsViewState<P extends BulkOperationsProvider>
    extends State<BulkOperationsView<P>> {
  final TextEditingController _jumpController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<P>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchOperations();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<P>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.refreshList();
  }

  Future<bool> _confirm({
    required String title,
    required String label,
    required Color color,
    required Widget content,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(label),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  String _nounOf(BulkOperation operation) =>
      operation.targetType == 'ROLE' ? 'role' : widget.noun;

  /// A 409 lists the later changes the undo would also discard; a second
  /// confirmation forces it.
  Future<void> _undo(BulkOperation operation) async {
    final provider = context.read<P>();
    final noun = _nounOf(operation);
    final proceed = await _confirm(
      title: 'Undo operation #${operation.id}?',
      label: 'Undo',
      color: roleWarningColor,
      content: Text(
        'Restore everything it changed to how it was before it ran. The undo '
        'is itself recorded, so it can be reversed too.\n\n'
        '${operation.label} — ${counted(operation.subjects, noun)}',
      ),
    );
    if (!proceed) return;
    final outcome = await provider.undo(operation.id);
    if (outcome.conflicts.isEmpty || !mounted) return;

    final force = await _confirm(
      title: 'Later changes would be lost',
      label: 'Force undo',
      color: AppTheme.dangerColor,
      content: Text(
        'Later changes touched the same ${noun}s:\n'
        '${outcome.conflicts.map((c) => '• #${c.id} ${c.operation.replaceAll('_', ' ').toLowerCase()} — ${roleDateTime(c.createdAt)}').join('\n')}'
        '\n\nForcing the undo discards those changes for the overlapping '
        '${noun}s as well.',
      ),
    );
    if (force) await provider.undo(operation.id, force: true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();

    return AppShell(
      currentRoute: widget.currentRoute,
      bottomNavBar: provider.operations.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: widget.backTooltip,
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: widget.title,
              subtitle:
                  widget.subtitle ?? 'Bulk grant and revoke on ${widget.noun}s',
            ),
            ..._body(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(P provider) {
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 130),
      ),
    ];
    Widget fill(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: child);

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (!provider.hasViewPermission) {
      return [
        fill(
          NoPermissionDialog(requiredPermission: provider.requiredPermission),
        ),
      ];
    }
    return switch (provider.listStatus) {
      DataUiStatus.initial => const [],
      DataUiStatus.loading => skeleton,
      DataUiStatus.error => [
        fill(
          RoleMessageView(
            icon: Icons.error_outline_rounded,
            message: provider.listError ?? 'Failed to load operations',
            onAction: provider.refreshList,
          ),
        ),
      ],
      DataUiStatus.empty => [
        fill(
          const RoleMessageView(
            icon: Icons.inbox_outlined,
            message: 'No bulk operations yet.',
          ),
        ),
      ],
      DataUiStatus.loaded => [
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          sliver: SliverList.builder(
            itemCount: provider.operations.length,
            itemBuilder: (context, index) {
              final operation = provider.operations[index];
              return _OperationCard(
                operation: operation,
                noun: _nounOf(operation),
                undoing: provider.undoingId == operation.id,
                onUndo:
                    operation.canUndo &&
                        provider.canUndo(operation.permissionKind)
                    ? () => _undo(operation)
                    : null,
                busy: provider.undoingId != null,
              );
            },
          ),
        ),
      ],
    };
  }
}

class _OperationCard extends StatelessWidget {
  final BulkOperation operation;
  final String noun;

  /// Null when there is nothing to undo, or the user may not.
  final VoidCallback? onUndo;
  final bool undoing;

  /// Another undo is running; only one at a time.
  final bool busy;

  const _OperationCard({
    required this.operation,
    required this.noun,
    this.onUndo,
    this.undoing = false,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (operation.operation) {
      'GRANT_ALL' => roleSuccessColor,
      'REVOKE_ALL' => AppTheme.dangerColor,
      'APPLY_DEFAULTS' => AppTheme.primaryColor,
      'SEED_DEFAULTS' => Colors.teal,
      _ => Colors.blueGrey,
    };
    final names = operation.subjectNames;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            // The chips drop under the number when the label is a long one.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '#${operation.id}'
                    '${operation.undoOf != null ? ' · undo of #${operation.undoOf}' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      GenericChip(label: operation.label, color: color),
                      if (!operation.canUndo)
                        const GenericChip(
                          label: 'Undone',
                          color: Colors.blueGrey,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              operation.targetAll
                  ? 'All ${noun}s (${operation.subjects})'
                  : counted(operation.subjects, noun),
              style: theme.textTheme.bodySmall,
            ),
            if (names.isNotEmpty)
              Text(
                '${names.take(3).join(', ')}'
                '${operation.subjects > 3 ? ' +${operation.subjects - 3}' : ''}',
                style: theme.textTheme.labelLarge,
              ),
            if (operation.reason.isNotEmpty)
              Text(
                'Reason: ${operation.reason}',
                style: theme.textTheme.labelLarge,
              ),
            Text(
              '${operation.performedBy ?? 'System'} · '
              '${roleDateTime(operation.createdAt)}',
              style: theme.textTheme.labelMedium,
            ),
            if (onUndo != null)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onUndo,
                  icon: undoing
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.undo_rounded),
                  label: const Text('Undo'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
