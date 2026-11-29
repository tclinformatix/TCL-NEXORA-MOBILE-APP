/// A grid read the other way round: how much of it is granted, and what.
/// Shared by the role page and the default permissions page.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/permissions/permission_matrix_models.dart';
import '../../../providers/permissionProviders/permission_grid_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/role_utils.dart';

/// The loading or failed state of a grid not yet read.
Widget _gridPending(PermissionGridProvider matrix) =>
    matrix.status == DataUiStatus.error
    ? RoleMessageView(
        message: matrix.error ?? 'Failed to load the access summary',
        onAction: matrix.load,
      )
    : const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );

/// "… grants X of Y permissions", a progress bar and the button to change them.
class AccessCoverage extends StatelessWidget {
  final PermissionGridProvider matrix;

  /// "This role", "The default role".
  final String subject;

  /// Null when the user may not edit.
  final VoidCallback? onEdit;

  const AccessCoverage({
    super.key,
    required this.matrix,
    required this.subject,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final data = matrix.full;
    if (data == null) return _gridPending(matrix);
    final summary = AccessSummary.fromMatrix(data);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          summary.held == 0
              ? '$subject grants no permissions yet.'
              : '$subject grants ${summary.held} of ${summary.available} '
                    'permissions, across ${summary.modules.length} of '
                    '${summary.moduleTotal} modules (${summary.percent}%).',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: summary.available == 0 ? 0 : summary.held / summary.available,
          minHeight: 6,
          borderRadius: BorderRadius.circular(4),
        ),
        if (onEdit != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(
                summary.held == 0 ? 'Grant permissions' : 'Edit permissions',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Only what is granted, grouped by module, under a search field that stays put.
class AccessSummaryView<P extends PermissionGridProvider>
    extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final String emptyMessage;

  /// Room under the list, for a floating button.
  final double bottomPadding;

  const AccessSummaryView({
    super.key,
    required this.onRefresh,
    required this.emptyMessage,
    this.bottomPadding = 16,
  });

  @override
  State<AccessSummaryView<P>> createState() => _AccessSummaryViewState<P>();
}

class _AccessSummaryViewState<P extends PermissionGridProvider>
    extends State<AccessSummaryView<P>>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _search = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final matrix = context.watch<P>();
    final data = matrix.full;
    final summary = data == null ? null : AccessSummary.fromMatrix(data);

    return Column(
      children: [
        if (summary != null && summary.held > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: CustomTextFormField(
              controller: _search,
              hint: 'Search module, feature or action…',
              prefixIcon: const Icon(Icons.search_rounded),
              onChanged: (_) => setState(() {}),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: ListView(
              // Pull to refresh works even when the list does not fill.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 8, 16, widget.bottomPadding),
              children: _access(context, matrix, summary),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _access(BuildContext context, P matrix, AccessSummary? summary) {
    final theme = Theme.of(context);
    if (summary == null) return [_gridPending(matrix)];

    final modules = summary.search(_search.text);
    final searching = _search.text.trim().isNotEmpty;

    return [
      if (summary.held == 0)
        RoleMessageView(
          icon: Icons.lock_outline_rounded,
          message: widget.emptyMessage,
        )
      else ...[
        if (modules.isEmpty)
          RoleMessageView(
            message: 'Nothing granted matches “${_search.text.trim()}”.',
          ),
        for (final module in modules)
          Card(
            // A search opens what it returns.
            key: ValueKey('${module.key}|$searching'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              shape: const Border(),
              initiallyExpanded: searching,
              title: Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: Text(module.label, style: theme.textTheme.bodySmall),
                  ),
                  if (module.isFull)
                    const GenericChip(
                      label: 'Full access',
                      color: roleSuccessColor,
                    ),
                ],
              ),
              subtitle: Text(
                '${counted(module.features.length, 'feature')} · '
                '${module.held} of ${module.available} permissions',
                style: theme.textTheme.labelLarge,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final feature in module.features)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          feature.label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final action in feature.actionLabels)
                              OutlinedChip(label: action, color: Colors.blue),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
      if (!searching && summary.emptyModules.isNotEmpty)
        ExpansionTile(
          shape: const Border(),
          tilePadding: EdgeInsets.zero,
          title: Text(
            'No access in ${counted(summary.emptyModules.length, 'other module')}',
            style: theme.textTheme.labelLarge,
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final label in summary.emptyModules)
                    GenericChip(label: label, color: Colors.blueGrey),
                ],
              ),
            ),
          ],
        ),
    ];
  }
}
