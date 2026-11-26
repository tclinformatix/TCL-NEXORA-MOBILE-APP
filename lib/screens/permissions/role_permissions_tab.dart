import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/permission_matrix_models.dart';
import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_matrix_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import 'utils/role_utils.dart';

/// The feature × action grid as a phone reads it: modules that open onto their
/// features, each with one toggle per action it offers. Changes are staged and
/// applied together.
class RolePermissionsTab extends StatefulWidget {
  final Future<void> Function() onChanged;

  const RolePermissionsTab({super.key, required this.onChanged});

  @override
  State<RolePermissionsTab> createState() => _RolePermissionsTabState();
}

class _RolePermissionsTabState extends State<RolePermissionsTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<RoleMatrixProvider>().search,
  );
  Timer? _debounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) context.read<RoleMatrixProvider>().setSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    context.read<RoleMatrixProvider>().setSearch('');
  }

  Future<void> _confirmApply(RoleMatrixProvider matrix) async {
    final grants = matrix.draft.grants;
    final revokes = matrix.draft.revokes;
    final hidden = matrix.hiddenChangedFeatureCount;
    final count = matrix.draft.changeCount;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        List<Widget> list(
          String title,
          Color color,
          List<PermissionPair> pairs,
        ) => pairs.isEmpty
            ? const []
            : [
                const SizedBox(height: 12),
                Text(
                  '$title (${pairs.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final p in pairs.take(20))
                  Text(
                    '${p.feature}: ${p.action}',
                    style: theme.textTheme.labelLarge,
                  ),
                if (pairs.length > 20)
                  Text(
                    '+${pairs.length - 20} more',
                    style: theme.textTheme.labelMedium,
                  ),
              ];

        return AlertDialog(
          title: Text('Apply ${counted(count, 'permission change')}?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hidden > 0)
                  Text(
                    'Includes changes to ${counted(hidden, 'feature')} not '
                    'shown by the current search.',
                    style: theme.textTheme.bodySmall,
                  ),
                ...list('Access to grant', roleSuccessColor, grants),
                ...list('Access to revoke', AppTheme.dangerColor, revokes),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Apply changes'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    if (await matrix.apply()) await widget.onChanged();
  }

  /// Grants or clears one action across every listed feature.
  void _openColumnSheet(RoleMatrixProvider matrix) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 8,
          ),
          child: ListenableBuilder(
            listenable: matrix,
            builder: (context, _) => CustomScrollView(
              shrinkWrap: true,
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.checklist_rounded,
                  title: 'An action on all listed features',
                  onClose: () => Navigator.pop(sheetContext),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      for (final action in matrix.shown?.actions ?? const [])
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(action.label),
                          value: matrix.isActionFullyGranted(action.name),
                          onChanged: (value) =>
                              matrix.setAction(action.name, value == true),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final matrix = context.watch<RoleMatrixProvider>();
    final canEdit = context.watch<RoleDetailsProvider>().canEditPermissions;
    final data = matrix.shown;
    final changes = matrix.draft.changeCount;
    final hidden = matrix.hiddenChangedFeatureCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: CustomTextFormField(
                  controller: _search,
                  hint: 'Search feature or action…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _search.text.isNotEmpty
                      ? IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                ),
              ),
              _menu(matrix, canEdit),
            ],
          ),
        ),
        if (data != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    '${matrix.full?.grantedTotal ?? 0} granted · '
                    '${counted(data.features.length, 'feature')} listed',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                if (matrix.status == DataUiStatus.loading)
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: matrix.load,
            child: _grid(matrix, canEdit),
          ),
        ),
        if (changes > 0)
          RoleStagedChangesBar(
            summary:
                '${counted(changes, 'unsaved change')}'
                '${hidden > 0 ? ' ($hidden hidden by search)' : ''}',
            busy: matrix.isSubmitting,
            onDiscard: matrix.discard,
            onApply: () => _confirmApply(matrix),
          ),
      ],
    );
  }

  Widget _menu(RoleMatrixProvider matrix, bool canEdit) {
    final data = matrix.shown;
    final canExpand = matrix.search.isEmpty && (data?.modules.length ?? 0) > 1;
    final entries = <PopupMenuEntry<void>>[
      if (canExpand)
        PopupMenuItem(
          onTap: () => matrix.setAllExpanded(!matrix.allExpanded),
          child: Text(matrix.allExpanded ? 'Collapse all' : 'Expand all'),
        ),
      if (canEdit) ...[
        PopupMenuItem(
          onTap: matrix.applyStandardSet,
          child: const Text('Standard set (view, create, update, delete)'),
        ),
        PopupMenuItem(
          onTap: () => _openColumnSheet(matrix),
          child: const Text('Grant or clear an action…'),
        ),
      ],
    ];
    return PopupMenuButton<void>(
      tooltip: 'Permission actions',
      enabled: data != null && entries.isNotEmpty,
      itemBuilder: (_) => entries,
    );
  }

  Widget _grid(RoleMatrixProvider matrix, bool canEdit) {
    final data = matrix.shown;
    Widget fill(Widget child) => CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );

    if (matrix.status == DataUiStatus.error) {
      return fill(
        RoleMessageView(
          message: matrix.error ?? 'Failed to load permissions',
          onAction: matrix.load,
        ),
      );
    }
    if (data == null) {
      return fill(const Center(child: CircularProgressIndicator()));
    }
    if (data.features.isEmpty) {
      return fill(
        const RoleMessageView(message: 'No features match this search.'),
      );
    }

    // Module headings, each followed by its features when open.
    final entries = <Object>[
      for (final module in data.modules) ...[
        module,
        if (matrix.isExpanded(module.key)) ...module.features,
      ],
    ];

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) => switch (entries[index]) {
              final MatrixModule module => _moduleHeader(matrix, module),
              final MatrixFeature feature => _featureTile(
                matrix,
                data.actions,
                feature,
                canEdit,
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }

  Widget _moduleHeader(RoleMatrixProvider matrix, MatrixModule module) {
    final theme = Theme.of(context);
    var granted = 0;
    var changed = 0;
    for (final feature in module.features) {
      for (final action in feature.cells.keys) {
        if (isGrantedState(matrix.draft.stateOf(feature, action))) granted++;
        if (matrix.draft.isChanged(feature.name, action)) changed++;
      }
    }
    final collapsible =
        matrix.search.isEmpty && (matrix.shown?.modules.length ?? 0) > 1;

    return InkWell(
      key: ValueKey('module-${module.key}'),
      onTap: collapsible ? () => matrix.toggleModule(module.key) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          spacing: 8,
          children: [
            if (collapsible)
              Icon(
                matrix.isExpanded(module.key)
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 20,
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    module.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${counted(module.features.length, 'feature')} · '
                    '$granted granted',
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
            if (changed > 0)
              GenericChip(label: '$changed unsaved', color: roleWarningColor),
          ],
        ),
      ),
    );
  }

  Widget _featureTile(
    RoleMatrixProvider matrix,
    List<MatrixAction> actions,
    MatrixFeature feature,
    bool canEdit,
  ) {
    final theme = Theme.of(context);
    final isMatch = feature.searchMatch == 'match';
    final isParent = feature.searchMatch == 'ancestor';

    return Padding(
      key: ValueKey('feature-${feature.name}'),
      padding: EdgeInsets.only(left: 12.0 * feature.depth.clamp(0, 3)),
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: isMatch
              ? const BorderSide(color: AppTheme.primaryColor)
              : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          feature.label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: isParent
                                ? theme.textTheme.labelLarge?.color
                                : null,
                          ),
                        ),
                        Text(
                          [
                            feature.name,
                            if (feature.source != 'hrm') feature.source,
                            if (isParent) 'parent',
                          ].join(' · '),
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  if (canEdit && feature.cells.isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: matrix.draft.isRowFullyGranted(feature)
                          ? 'Clear ${feature.label}'
                          : 'Grant all of ${feature.label}',
                      onPressed: () => matrix.toggleRow(feature),
                      icon: Icon(
                        matrix.draft.isRowFullyGranted(feature)
                            ? Icons.remove_done_rounded
                            : Icons.done_all_rounded,
                        size: 20,
                      ),
                    ),
                ],
              ),
              if (feature.cells.isEmpty)
                Text(
                  'No permissions of its own',
                  style: theme.textTheme.labelMedium,
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    // The grid's column order, not the cell map's.
                    for (final action in actions)
                      if (feature.cells.containsKey(action.name))
                        _ActionToggle(
                          label: action.label,
                          granted: isGrantedState(
                            matrix.draft.stateOf(feature, action.name),
                          ),
                          changed: matrix.draft.isChanged(
                            feature.name,
                            action.name,
                          ),
                          onTap: canEdit
                              ? () => matrix.toggleCell(feature, action.name)
                              : null,
                        ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One cell of the grid: filled when granted, ringed amber while unsaved.
class _ActionToggle extends StatelessWidget {
  final String label;
  final bool granted;
  final bool changed;
  final VoidCallback? onTap;

  const _ActionToggle({
    required this.label,
    required this.granted,
    required this.changed,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = granted ? AppTheme.primaryColor : Colors.blueGrey;
    return Semantics(
      checked: granted,
      button: onTap != null,
      child: Material(
        color: granted ? color.withAlpha(35) : Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: changed ? roleWarningColor : color.withAlpha(90),
            width: changed ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Icon(
                  granted
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  size: 16,
                  color: color,
                ),
                Flexible(child: Text(label, style: theme.textTheme.labelLarge)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
